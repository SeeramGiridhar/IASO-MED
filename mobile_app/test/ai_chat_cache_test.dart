import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iaso_med_mobile/core/ai_chat_cache.dart';

void main() {
  group('buildAiCacheKey', () {
    test('normalizes whitespace and case deterministically', () {
      final a = buildAiCacheKey(language: 'EN', prompt: '  What is   normal BP? ');
      final b = buildAiCacheKey(language: 'en', prompt: 'what is normal bp?');
      expect(a, equals(b));
      expect(a.length, equals(64));
    });

    test('produces different keys for different languages', () {
      final en = buildAiCacheKey(language: 'en', prompt: 'Normal BP');
      final te = buildAiCacheKey(language: 'te-en', prompt: 'Normal BP');
      expect(en, isNot(equals(te)));
    });
  });

  group('AiChatCache L1 / L2 / L3', () {
    test('returns L1 hit on repeated prompt in memory', () async {
      final cache = AiChatCache(maxL1Entries: 2);
      await cache.put(
        language: 'en',
        prompt: 'What is normal BP?',
        reply: 'Around 120/80 mmHg is considered normal.',
      );

      final hit = await cache.get(language: 'en', prompt: 'what is normal bp?');
      expect(hit, isNotNull);
      expect(hit!.layer, equals('L1'));
      expect(hit.text, contains('120/80'));
    });

    test('evicts oldest L1 and L2 entry when max entries exceeded', () async {
      final cache = AiChatCache(maxL1Entries: 2, maxL2Entries: 2);
      await cache.put(language: 'en', prompt: 'q1', reply: 'a1');
      await cache.put(language: 'en', prompt: 'q2', reply: 'a2');
      await cache.put(language: 'en', prompt: 'q3', reply: 'a3');

      expect(await cache.get(language: 'en', prompt: 'q1'), isNull);
      expect((await cache.get(language: 'en', prompt: 'q2'))?.layer, equals('L1'));
      expect((await cache.get(language: 'en', prompt: 'q3'))?.layer, equals('L1'));
    });

    test('serves L2 disk hit on fresh cache instance and backfills L1', () async {
      final tempDir = await Directory.systemTemp.createTemp('iaso_cache_test_');
      addTearDown(() => tempDir.delete(recursive: true));
      final cacheFile = File('${tempDir.path}${Platform.pathSeparator}ai_chat_cache.json');

      final writer = AiChatCache(diskFileProvider: () async => cacheFile);
      await writer.put(language: 'en', prompt: 'Explain HbA1c', reply: '3-month average sugar.');

      final reader = AiChatCache(diskFileProvider: () async => cacheFile);
      final l2Hit = await reader.get(language: 'en', prompt: 'explain hba1c');
      expect(l2Hit?.layer, equals('L2'));
      expect(l2Hit?.text, equals('3-month average sugar.'));

      // Next read should now come from L1 RAM.
      final l1Hit = await reader.get(language: 'en', prompt: 'explain hba1c');
      expect(l1Hit?.layer, equals('L1'));
    });

    test('serves L3 remote hit and backfills L1 and L2', () async {
      final tempDir = await Directory.systemTemp.createTemp('iaso_l3_test_');
      addTearDown(() => tempDir.delete(recursive: true));
      final cacheFile = File('${tempDir.path}${Platform.pathSeparator}ai_chat_cache.json');
      int remoteCalls = 0;

      final cache = AiChatCache(
        diskFileProvider: () async => cacheFile,
        remoteLookup: (hash, lang) async {
          remoteCalls++;
          return 'Cached from Supabase L3';
        },
      );

      final hit1 = await cache.get(language: 'en', prompt: 'Vitamin D tips');
      expect(hit1?.layer, equals('L3'));
      expect(hit1?.text, equals('Cached from Supabase L3'));
      expect(remoteCalls, equals(1));

      final hit2 = await cache.get(language: 'en', prompt: 'Vitamin D tips');
      expect(hit2?.layer, equals('L1'));
      expect(remoteCalls, equals(1));
    });

    test('ignores expired L1 and L2 entries', () async {
      int fakeNow = 1000;
      final cache = AiChatCache(
        l1Ttl: const Duration(seconds: 10),
        l2Ttl: const Duration(seconds: 10),
        nowMs: () => fakeNow,
      );
      await cache.put(language: 'en', prompt: 'test', reply: 'reply');
      fakeNow += 15000;

      expect(await cache.get(language: 'en', prompt: 'test'), isNull);
    });
  });

  group('Smart Topic-Based Cache & Urgent Bypass', () {
    test('detects common health topics across English and Teluglish', () {
      expect(detectHealthTopic('nak fever undhi'), equals('fever'));
      expect(detectHealthTopic('jwaram vachindi'), equals('fever'));
      expect(detectHealthTopic('bp ekkuva undi'), equals('bp'));
      expect(detectHealthTopic('explain my hba1c report'), equals('hba1c'));
      expect(detectHealthTopic('hello how are you'), isNull);
    });

    test('reuses cached topic answer for differently worded fever question', () async {
      final cache = AiChatCache();
      await cache.put(
        language: 'te-en',
        prompt: 'nak fever undhi',
        reply: 'Rest teesukondi, fluids ekkuva tagandi, temp track cheyandi.',
      );

      final related = await cache.get(
        language: 'te-en',
        prompt: 'mild fever vachindi em cheyali?',
      );
      expect(related, isNotNull);
      expect(related!.layer, equals('Topic'));
      expect(related.topic, equals('fever'));
      expect(related.isTopicMatch, isTrue);
      expect(related.text, contains('fluids'));
    });

    test('bypasses cache for urgent symptom prompts', () async {
      final cache = AiChatCache();
      await cache.put(
        language: 'en',
        prompt: 'I have fever',
        reply: 'General fever home care.',
      );

      expect(
        await cache.get(language: 'en', prompt: 'fever with chest pain'),
        isNull,
      );
      expect(isUrgentSymptomPrompt('shortness of breath'), isTrue);
    });

    test('persists topic cache entries to L2 disk across fresh instances', () async {
      final tempDir = await Directory.systemTemp.createTemp('iaso_topic_test_');
      addTearDown(() => tempDir.delete(recursive: true));
      final cacheFile = File('${tempDir.path}${Platform.pathSeparator}ai_chat_cache.json');

      final writer = AiChatCache(diskFileProvider: () async => cacheFile);
      await writer.put(
        language: 'en',
        prompt: 'I have fever',
        reply: 'Stay hydrated and monitor temperature.',
      );

      final reader = AiChatCache(diskFileProvider: () async => cacheFile);
      final hit = await reader.get(language: 'en', prompt: 'what to eat during fever?');
      expect(hit, isNotNull);
      expect(hit!.layer, equals('Topic'));
      expect(hit.topic, equals('fever'));
    });
  });
}
