import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Shared realtime conversations list using Supabase `conversations` & `messages` tables.
class MessagesView extends StatefulWidget {
  final String? userId;
  final String userRole;

  const MessagesView({
    super.key,
    required this.userId,
    required this.userRole,
  });

  @override
  State<MessagesView> createState() => _MessagesViewState();
}

class _MessagesViewState extends State<MessagesView> {
  bool _loading = false;
  List<Map<String, dynamic>> _conversations = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadConversations();
  }

  Future<void> _loadConversations() async {
    final uid = widget.userId;
    if (uid == null || uid.isEmpty) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final column = widget.userRole == 'doctor' ? 'doctor_id' : 'patient_id';
      final rows = await Supabase.instance.client
          .from('conversations')
          .select('id, patient_id, doctor_id, last_message_preview, last_message_at')
          .eq(column, uid)
          .order('last_message_at', ascending: false);

      if (!mounted) return;
      setState(() {
        _conversations = (rows as List<dynamic>).whereType<Map<String, dynamic>>().toList();
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Failed to load conversations. Pull to retry.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _loadConversations,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          if (widget.userId == null)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Sign in to view your realtime messages.'),
              ),
            )
          else if (_loading && _conversations.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_conversations.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No conversations yet. Book a doctor visit to start chatting.'),
              ),
            )
          else
            for (final conv in _conversations)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.chat_rounded, size: 18)),
                  title: Text(
                    widget.userRole == 'doctor' ? 'Patient Conversation' : 'Doctor Conversation',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    (conv['last_message_preview'] ?? 'Tap to open chat').toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ConversationChatScreen(
                        conversationId: conv['id'].toString(),
                        currentUserId: widget.userId!,
                      ),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

/// 1-to-1 live chat powered by Supabase Realtime (`stream`).
class ConversationChatScreen extends StatefulWidget {
  final String conversationId;
  final String currentUserId;

  const ConversationChatScreen({
    super.key,
    required this.conversationId,
    required this.currentUserId,
  });

  @override
  State<ConversationChatScreen> createState() => _ConversationChatScreenState();
}

class _ConversationChatScreenState extends State<ConversationChatScreen> {
  final _controller = TextEditingController();
  bool _sending = false;
  late final Stream<List<Map<String, dynamic>>> _stream = Supabase.instance.client
      .from('messages')
      .stream(primaryKey: ['id'])
      .eq('conversation_id', widget.conversationId)
      .order('created_at', ascending: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final content = _controller.text.trim();
    if (content.isEmpty || _sending) return;

    _controller.clear();
    setState(() => _sending = true);

    try {
      final client = Supabase.instance.client;
      await client.from('messages').insert({
        'conversation_id': widget.conversationId,
        'sender_id': widget.currentUserId,
        'content': content,
      });
      await client.from('conversations').update({
        'last_message_preview': content,
        'last_message_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', widget.conversationId);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to send message. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Realtime Chat')),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: _stream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(child: Text('Error loading messages.'));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final msgs = snapshot.data!;
                if (msgs.isEmpty) {
                  return const Center(child: Text('No messages yet. Say hello!'));
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: msgs.length,
                  itemBuilder: (context, index) {
                    final m = msgs[index];
                    final isMine = m['sender_id']?.toString() == widget.currentUserId;
                    return Align(
                      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        constraints: const BoxConstraints(maxWidth: 300),
                        decoration: BoxDecoration(
                          color: isMine
                              ? theme.colorScheme.primary
                              : theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          (m['content'] ?? '').toString(),
                          style: TextStyle(
                            color: isMine
                                ? theme.colorScheme.onPrimary
                                : theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: const InputDecoration(
                      hintText: 'Write a message…',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Send message',
                  onPressed: _sending ? null : _send,
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
