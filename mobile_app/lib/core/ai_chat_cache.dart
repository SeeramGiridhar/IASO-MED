import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Result returned when an AI chat reply is served from cache.
class AiCacheHit {
  final String text;

  /// Cache layer that served the hit: 'L1' (RAM), 'L2' (disk), 'L3' (Supabase DB), or 'Topic'.
  final String layer;

  /// Matched health topic tag when served via topic-based fallback.
  final String? topic;

  /// True when matched by health topic rather than exact prompt hash.
  final bool isTopicMatch;

  const AiCacheHit({
    required this.text,
    required this.layer,
    this.topic,
    this.isTopicMatch = false,
  });
}

class _CacheEntry {
  final String text;
  final int expiresAtMs;
  final String? topic;

  const _CacheEntry({
    required this.text,
    required this.expiresAtMs,
    this.topic,
  });

  bool isExpired(int nowMs) => nowMs >= expiresAtMs;

  Map<String, dynamic> toJson() => {
        'text': text,
        'expiresAtMs': expiresAtMs,
        if (topic != null) 'topic': topic,
      };

  static _CacheEntry? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final text = raw['text']?.toString();
    final expiresAtMs = raw['expiresAtMs'];
    final topic = raw['topic']?.toString();
    if (text == null || text.isEmpty || expiresAtMs is! int) return null;
    return _CacheEntry(
      text: text,
      expiresAtMs: expiresAtMs,
      topic: (topic != null && topic.isNotEmpty) ? topic : null,
    );
  }
}

/// Urgent symptoms that must always bypass cache and call fresh AI guidance.
const List<String> _urgentKeywords = [
  'chest pain',
  'breathing',
  'shortness of breath',
  'bleeding',
  'unconscious',
  'fainting',
  'seizure',
  'stroke',
  'heart attack',
  'emergency',
  'severe pain',
  'blood vomiting',
  'suicide',
];

bool isUrgentSymptomPrompt(String prompt) {
  final lower = prompt.toLowerCase();
  for (final kw in _urgentKeywords) {
    if (lower.contains(kw)) return true;
  }
  return false;
}

/// Maps common health questions (English & Teluglish) to a canonical topic tag.
const Map<String, List<String>> _topicKeywords = {
  'fever': ['fever', 'jwaram', 'temp', 'temperature', 'high temp'],
  'cold': ['cold', 'jalubu', 'runny nose', 'sneezing', 'blocked nose'],
  'cough': ['cough', 'daggu', 'sore throat', 'throat pain'],
  'headache': ['headache', 'migraine', 'talanoppi', 'head pain'],
  'bp': ['blood pressure', 'bp', 'hypertension', 'low bp', 'high bp'],
  'diabetes': ['diabetes', 'sugar', 'glucose', 'insulin', 'blood sugar'],
  'hba1c': ['hba1c', 'a1c'],
  'cholesterol': ['cholesterol', 'lipid', 'triglyceride', 'ldl', 'hdl'],
  'thyroid': ['thyroid', 'tsh', 't3', 't4'],
  'hemoglobin': ['hemoglobin', 'haemoglobin', 'hb ', 'anemia', 'anaemia'],
  'vitamin_d': ['vitamin d', 'vit d'],
  'gastric': ['gastric', 'acidity', 'acid reflux', 'stomach pain', 'bloating', 'indigestion'],
  'body_pain': ['body pain', 'body aches', 'joint pain', 'muscle pain', 'fatigue', 'weakness'],
};

String? detectHealthTopic(String prompt) {
  final normalized = ' ${prompt.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')} ';
  for (final entry in _topicKeywords.entries) {
    for (final keyword in entry.value) {
      if (normalized.contains(keyword)) return entry.key;
    }
  }
  return null;
}

String formatTopicLabel(String topic) {
  switch (topic) {
    case 'bp':
      return 'BP';
    case 'hba1c':
      return 'HbA1c';
    case 'vitamin_d':
      return 'Vitamin D';
    case 'body_pain':
      return 'Body Pain';
    default:
      if (topic.isEmpty) return topic;
      return '${topic[0].toUpperCase()}${topic.substring(1)}';
  }
}

/// Normalizes language + prompt and returns a deterministic lowercase SHA-256 hex key.
String buildAiCacheKey({
  required String language,
  required String prompt,
}) {
  final normalizedLang = language.trim().toLowerCase();
  final normalizedPrompt = prompt.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  final payload = '$normalizedLang::$normalizedPrompt';
  return sha256.convert(utf8.encode(payload)).toString();
}

/// Multi-layer cache for AI health chat replies:
/// - L1: In-memory LRU map (instant same-session hits)
/// - L2: Local JSON file via `path_provider` (survives app restarts)
/// - L3: Optional Supabase `ai_cache` table lookup/save (shared across users)
class AiChatCache {
  final int maxL1Entries;
  final int maxL2Entries;
  final Duration l1Ttl;
  final Duration l2Ttl;
  final Future<File> Function()? _diskFileProvider;
  final Future<String?> Function(String hash, String language)? _remoteLookup;
  final Future<void> Function(String hash, String language, String prompt, String reply)? _remoteSave;
  final int Function() _nowMs;

  final LinkedHashMap<String, _CacheEntry> _l1 = LinkedHashMap<String, _CacheEntry>();
  bool _l2Loaded = false;
  final LinkedHashMap<String, _CacheEntry> _l2 = LinkedHashMap<String, _CacheEntry>();
  // Maps "<lang>::topic::<topic>" -> cached reply entry for smart wording-variation reuse.
  final Map<String, _CacheEntry> _topicCache = <String, _CacheEntry>{};

  String _topicKey(String language, String topic) => '${language.trim().toLowerCase()}::topic::$topic';

  AiChatCache({
    this.maxL1Entries = 50,
    this.maxL2Entries = 100,
    this.l1Ttl = const Duration(hours: 24),
    this.l2Ttl = const Duration(days: 7),
    Future<File> Function()? diskFileProvider,
    Future<String?> Function(String hash, String language)? remoteLookup,
    Future<void> Function(String hash, String language, String prompt, String reply)? remoteSave,
    int Function()? nowMs,
  })  : _diskFileProvider = diskFileProvider,
        _remoteLookup = remoteLookup,
        _remoteSave = remoteSave,
        _nowMs = nowMs ?? (() => DateTime.now().millisecondsSinceEpoch);

  /// Default app instance wired to local disk + safe Supabase `ai_cache` hooks.
  factory AiChatCache.defaultInstance() {
    return AiChatCache(
      diskFileProvider: () async {
        final dir = await getApplicationSupportDirectory();
        return File('${dir.path}${Platform.pathSeparator}ai_chat_cache.json');
      },
      remoteLookup: _defaultSupabaseLookup,
      remoteSave: _defaultSupabaseSave,
    );
  }

  static Future<String?> _defaultSupabaseLookup(String hash, String language) async {
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentSession == null) return null;
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final row = await client
          .from('ai_cache')
          .select('response_text')
          .eq('prompt_hash', hash)
          .eq('preferred_language', language)
          .gt('expires_at', nowIso)
          .maybeSingle();
      final text = row?['response_text']?.toString().trim();
      return (text != null && text.isNotEmpty) ? text : null;
    } catch (_) {
      // Safe fallback when `ai_cache` migration is not applied yet or offline.
      return null;
    }
  }

  static Future<void> _defaultSupabaseSave(
    String hash,
    String language,
    String prompt,
    String reply,
  ) async {
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentSession == null) return;
      final preview = prompt.length > 120 ? prompt.substring(0, 120) : prompt;
      final expiresIso = DateTime.now().toUtc().add(const Duration(days: 30)).toIso8601String();
      await client.from('ai_cache').upsert(
        {
          'prompt_hash': hash,
          'preferred_language': language,
          'prompt_preview': preview,
          'response_text': reply,
          'expires_at': expiresIso,
        },
        onConflict: 'prompt_hash',
        ignoreDuplicates: true,
      );
    } catch (_) {
      // Best-effort write; never block chat UX on cache errors.
    }
  }

  Future<void> _ensureL2Loaded() async {
    if (_l2Loaded) return;
    _l2Loaded = true;
    final provider = _diskFileProvider;
    if (provider == null) return;
    try {
      final file = await provider();
      if (!await file.exists()) return;
      final raw = jsonDecode(await file.readAsString());
      if (raw is! Map) return;
      final now = _nowMs();
      for (final entry in raw.entries) {
        final parsed = _CacheEntry.fromJson(entry.value);
        if (parsed != null && !parsed.isExpired(now)) {
          final k = entry.key.toString();
          _l2[k] = parsed;
          if (parsed.topic != null) {
            final langPrefix = k.contains('::topic::') ? k.split('::topic::').first : null;
            if (langPrefix != null) {
              _topicCache[k] = parsed;
            }
          }
        }
      }
    } catch (_) {
      // Ignore corrupt cache file and start fresh.
    }
  }

  Future<void> _persistL2() async {
    final provider = _diskFileProvider;
    if (provider == null) return;
    try {
      final file = await provider();
      await file.parent.create(recursive: true);
      final encoded = jsonEncode(_l2.map((k, v) => MapEntry(k, v.toJson())));
      await file.writeAsString(encoded);
    } catch (_) {
      // Ignore disk write errors silently.
    }
  }

  void _putL1(String key, String text, int nowMs, {String? topic}) {
    _l1.remove(key);
    _l1[key] = _CacheEntry(
      text: text,
      expiresAtMs: nowMs + l1Ttl.inMilliseconds,
      topic: topic,
    );
    while (_l1.length > maxL1Entries) {
      _l1.remove(_l1.keys.first);
    }
  }

  void _putL2(String key, String text, int nowMs, {String? topic}) {
    _l2.remove(key);
    _l2[key] = _CacheEntry(
      text: text,
      expiresAtMs: nowMs + l2Ttl.inMilliseconds,
      topic: topic,
    );
    while (_l2.length > maxL2Entries) {
      _l2.remove(_l2.keys.first);
    }
  }

  /// Checks L1 (RAM) -> L2 (disk) -> L3 (Supabase DB) -> Smart Topic fallback.
  /// Urgent symptom prompts always bypass cache so users get fresh AI guidance.
  Future<AiCacheHit?> get({
    required String language,
    required String prompt,
  }) async {
    if (isUrgentSymptomPrompt(prompt)) return null;

    final lang = language.trim().toLowerCase();
    final key = buildAiCacheKey(language: lang, prompt: prompt);
    final now = _nowMs();

    // L1: RAM LRU lookup
    final mem = _l1[key];
    if (mem != null) {
      if (!mem.isExpired(now)) {
        _l1.remove(key);
        _l1[key] = mem;
        return AiCacheHit(text: mem.text, layer: 'L1');
      }
      _l1.remove(key);
    }

    // L2: Local disk lookup
    await _ensureL2Loaded();
    final disk = _l2[key];
    if (disk != null) {
      if (!disk.isExpired(now)) {
        _putL1(key, disk.text, now, topic: disk.topic);
        return AiCacheHit(text: disk.text, layer: 'L2');
      }
      _l2.remove(key);
    }

    // L3: Shared Supabase `ai_cache` table lookup
    final lookup = _remoteLookup;
    if (lookup != null) {
      final remote = await lookup(key, lang);
      if (remote != null && remote.isNotEmpty) {
        final topic = detectHealthTopic(prompt);
        _putL1(key, remote, now, topic: topic);
        _putL2(key, remote, now, topic: topic);
        if (topic != null) {
          final tk = _topicKey(lang, topic);
          final entry = _CacheEntry(
            text: remote,
            expiresAtMs: now + l2Ttl.inMilliseconds,
            topic: topic,
          );
          _topicCache[tk] = entry;
          _l2[tk] = entry;
        }
        await _persistL2();
        return AiCacheHit(text: remote, layer: 'L3');
      }
    }

    // Smart Topic-Based fallback: reuse cached info for related wording on same topic.
    final topic = detectHealthTopic(prompt);
    if (topic != null) {
      final tk = _topicKey(lang, topic);
      final topicEntry = _topicCache[tk];
      if (topicEntry != null && !topicEntry.isExpired(now)) {
        return AiCacheHit(
          text: topicEntry.text,
          layer: 'Topic',
          topic: topic,
          isTopicMatch: true,
        );
      }
      _topicCache.remove(tk);
    }

    return null;
  }

  /// Stores a successful AI reply in L1, L2, topic index, and best-effort L3.
  Future<void> put({
    required String language,
    required String prompt,
    required String reply,
  }) async {
    final cleanReply = reply.trim();
    if (cleanReply.isEmpty) return;

    final lang = language.trim().toLowerCase();
    final key = buildAiCacheKey(language: lang, prompt: prompt);
    final now = _nowMs();
    final topic = isUrgentSymptomPrompt(prompt) ? null : detectHealthTopic(prompt);

    _putL1(key, cleanReply, now, topic: topic);
    await _ensureL2Loaded();
    _putL2(key, cleanReply, now, topic: topic);

    if (topic != null) {
      final tk = _topicKey(lang, topic);
      final topicEntry = _CacheEntry(
        text: cleanReply,
        expiresAtMs: now + l2Ttl.inMilliseconds,
        topic: topic,
      );
      _topicCache[tk] = topicEntry;
      _l2[tk] = topicEntry;
    }

    await _persistL2();

    final save = _remoteSave;
    if (save != null) {
      await save(key, lang, prompt.trim(), cleanReply);
    }
  }
}
