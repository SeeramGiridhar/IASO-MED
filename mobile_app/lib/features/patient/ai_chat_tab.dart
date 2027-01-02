import 'package:flutter/material.dart';
import '../../core/ai_chat_cache.dart';
import '../../core/api_client.dart';
import '../shared/medical_disclaimer.dart';
import 'patient_models.dart';

class _ChatMessage {
  final bool isUser;
  final String text;
  final String? cacheLayer;
  final String? cacheTopic;
  final String? sourcePrompt;

  const _ChatMessage({
    required this.isUser,
    required this.text,
    this.cacheLayer,
    this.cacheTopic,
    this.sourcePrompt,
  });
}

/// Dedicated AI Health Assistant tab calling `/api/chat` in 4 languages:
/// English (`en`), Teluglish (`te-en`), Telugu (`te`), and Hindi (`hi`).
/// Uses multi-layer caching (L1 RAM -> L2 Disk -> L3 Supabase `ai_cache`)
/// to answer repeated health questions instantaneously and save Gemini calls.
class AiChatTab extends StatefulWidget {
  final IasoApiClient? apiClient;
  final AiChatCache? chatCache;

  const AiChatTab({super.key, this.apiClient, this.chatCache});

  @override
  State<AiChatTab> createState() => _AiChatTabState();
}

class _AiChatTabState extends State<AiChatTab> {
  final _controller = TextEditingController();
  late final IasoApiClient _api = widget.apiClient ?? IasoApiClient.shared;
  late final AiChatCache _cache = widget.chatCache ?? AiChatCache.defaultInstance();

  static const _quickPrompts = [
    'What is normal BP?',
    'Explain HbA1c test',
    'High cholesterol tips',
    'Vitamin D deficiency signs',
  ];

  String _language = 'en';
  bool _sending = false;
  final List<_ChatMessage> _messages = [
    const _ChatMessage(
      isUser: false,
      text: 'Hi! I am IASO AI. Ask me about lab reports, biomarkers, or health terms in English, Teluglish, Telugu, or Hindi.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _buildHistory() {
    final recent = _messages.length > 6 ? _messages.sublist(_messages.length - 6) : _messages;
    return recent
        .map((m) => '${m.isUser ? "User" : "Assistant"}: ${m.text}')
        .join('\n');
  }

  Future<void> _send([String? presetText, bool skipCache = false]) async {
    final text = (presetText ?? _controller.text).trim();
    if (text.isEmpty || _sending) return;

    final history = _buildHistory();
    if (presetText == null) _controller.clear();
    setState(() {
      _messages.add(_ChatMessage(isUser: true, text: text));
      _sending = true;
    });

    try {
      // Check multi-layer cache (L1 -> L2 -> L3 -> Smart Topic) unless user asked fresh.
      if (!skipCache) {
        final cached = await _cache.get(language: _language, prompt: text);
        if (cached != null) {
          if (!mounted) return;
          setState(() {
            _messages.add(_ChatMessage(
              isUser: false,
              text: cached.text,
              cacheLayer: cached.layer,
              cacheTopic: cached.topic,
              sourcePrompt: cached.isTopicMatch ? text : null,
            ));
          });
          return;
        }
      }

      final reply = await _api.sendChatMessage(
        message: text,
        history: history,
        preferredLanguage: _language,
      );
      final cleanReply = reply.trim();
      if (cleanReply.isNotEmpty) {
        await _cache.put(language: _language, prompt: text, reply: cleanReply);
      }
      if (!mounted) return;
      setState(() {
        _messages.add(_ChatMessage(
          isUser: false,
          text: cleanReply.isNotEmpty ? cleanReply : 'Sorry, I received an empty response.',
        ));
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.add(_ChatMessage(
          isUser: false,
          text: 'Error: ${e.toString().replaceFirst('Exception: ', '')}',
        ));
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _cacheLabel(String layer, String? topic) {
    switch (layer) {
      case 'L1':
        return 'Instant • L1 RAM';
      case 'L2':
        return 'Cached • L2 Device';
      case 'L3':
        return 'Shared • L3 DB';
      case 'Topic':
        return topic != null
            ? 'Related topic • ${formatTopicLabel(topic)}'
            : 'Related cached topic';
      default:
        return 'Cached';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bubbleMaxWidth = MediaQuery.sizeOf(context).width * 0.84;

    final headerSlivers = <Widget>[
      SliverToBoxAdapter(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Row(
            children: [
              const Icon(Icons.translate_rounded, size: 18),
              const SizedBox(width: 8),
              for (final entry in kSupportedLanguages.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(entry.value),
                    selected: _language == entry.key,
                    onSelected: (_) => setState(() => _language = entry.key),
                  ),
                ),
            ],
          ),
        ),
      ),
      if (_messages.length <= 2)
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
            child: Row(
              children: [
                for (final prompt in _quickPrompts)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      avatar: Icon(
                        Icons.bolt_rounded,
                        size: 15,
                        color: theme.colorScheme.secondary,
                      ),
                      label: Text(prompt, style: const TextStyle(fontSize: 12)),
                      onPressed: _sending ? null : () => _send(prompt),
                    ),
                  ),
              ],
            ),
          ),
        ),
      const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, 4, 12, 4),
          child: MedicalDisclaimerBanner(compact: true),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.all(12),
        sliver: SliverList.builder(
          itemCount: _messages.length,
          itemBuilder: (context, index) {
            final msg = _messages[index];
            return Align(
              alignment: msg.isUser ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                constraints: BoxConstraints(maxWidth: bubbleMaxWidth),
                decoration: BoxDecoration(
                  color: msg.isUser
                      ? theme.colorScheme.primary
                      : theme.colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                  border: msg.isUser
                      ? null
                      : Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      msg.text,
                      style: TextStyle(
                        color: msg.isUser
                            ? theme.colorScheme.onPrimary
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                    if (msg.cacheLayer != null) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.bolt_rounded,
                                size: 13,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                _cacheLabel(msg.cacheLayer!, msg.cacheTopic),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ],
                          ),
                          if (msg.sourcePrompt != null)
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
                                minimumSize: const Size(0, 22),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: _sending ? null : () => _send(msg.sourcePrompt, true),
                              icon: const Icon(Icons.refresh_rounded, size: 12),
                              label: const Text('Ask AI fresh', style: TextStyle(fontSize: 10)),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ];

    final inputBar = Padding(
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              decoration: const InputDecoration(
                hintText: 'Ask a health question…',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            tooltip: 'Send message',
            onPressed: _sending ? null : _send,
            icon: _sending
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send_rounded),
          ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final ultraTight =
            constraints.maxHeight.isFinite && constraints.maxHeight < 150;
        if (ultraTight) {
          return CustomScrollView(
            slivers: [
              ...headerSlivers,
              SliverToBoxAdapter(child: inputBar),
            ],
          );
        }
        return Column(
          children: [
            Expanded(
              child: CustomScrollView(slivers: headerSlivers),
            ),
            inputBar,
          ],
        );
      },
    );
  }
}
