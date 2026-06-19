import 'package:flutter/material.dart';
import 'package:localsend_app/model/chat/chat_message.dart';
import 'package:localsend_app/model/chat/contact.dart';
import 'package:localsend_app/model/chat/conversation.dart';
import 'package:localsend_app/pages/chat/theme/aimsg_theme.dart';
import 'package:localsend_app/provider/chat/chat_service_provider.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:intl/intl.dart';

class ChatHistoryPage extends StatefulWidget {
  const ChatHistoryPage({super.key});

  @override
  State<ChatHistoryPage> createState() => _ChatHistoryPageState();
}

class _ChatHistoryPageState extends State<ChatHistoryPage> with Refena {
  final TextEditingController _searchController = TextEditingController();
  final Map<String, Contact> _contactsCache = {};
  final Map<String, Conversation> _conversationsCache = {};
  String _query = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() => _query = _searchController.text.trim());
    });
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final db = ref.read(chatDbProvider);
    final contacts = await db.listContacts();
    final conversations = await db.listConversations();
    if (!mounted) return;
    setState(() {
      _contactsCache.clear();
      for (final c in contacts) {
        _contactsCache[c.fingerprint] = c;
      }
      _conversationsCache.clear();
      for (final c in conversations) {
        _conversationsCache[c.fingerprint] = c;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('聊天记录'),
        backgroundColor: AiMsgColors.card,
      ),
      backgroundColor: AiMsgColors.background,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AiMsgSpacing.md),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: '搜索聊天记录...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => _searchController.clear(),
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AiMsgRadius.card),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AiMsgSpacing.md,
                  vertical: AiMsgSpacing.sm,
                ),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<ChatMessage>>(
              future: _searchMessages(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final messages = snapshot.data ?? [];
                if (messages.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.search_off,
                          size: 64,
                          color: AiMsgColors.textSecondary.withOpacity(0.3),
                        ),
                        const SizedBox(height: AiMsgSpacing.md),
                        Text(
                          _query.isEmpty ? '输入关键词搜索' : '未找到相关记录',
                          style: const TextStyle(
                            color: AiMsgColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  );
                }
                return ListView.builder(
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    return _buildMessageTile(msg);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<List<ChatMessage>> _searchMessages() async {
    final db = ref.read(chatDbProvider);
    if (_query.isEmpty) {
      return const [];
    }

    // Get all messages and filter
    final conversations = await db.listConversations();
    final results = <ChatMessage>[];
    final lowerQuery = _query.toLowerCase();

    for (final conv in conversations) {
      final messages = await db.listMessages(conv.fingerprint, limit: 1000);
      for (final msg in messages) {
        if (msg.text != null && msg.text!.toLowerCase().contains(lowerQuery)) {
          results.add(msg);
        }
      }
    }

    results.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return results;
  }

  Widget _buildMessageTile(ChatMessage msg) {
    final contact = _contactsCache[msg.conversationFp];
    final displayName = contact?.alias ?? contact?.displayName ?? msg.conversationFp;
    final isSent = msg.senderFp == msg.conversationFp;
    final formattedDate = DateFormat('yyyy-MM-dd HH:mm')
        .format(DateTime.fromMillisecondsSinceEpoch(msg.timestamp));

    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: AiMsgSpacing.md,
        vertical: AiMsgSpacing.xs,
      ),
      child: InkWell(
        onTap: () => _viewFullConversation(msg.conversationFp),
        child: Padding(
          padding: const EdgeInsets.all(AiMsgSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    displayName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    formattedDate,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AiMsgColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AiMsgSpacing.sm),
              Row(
                children: [
                  Icon(
                    isSent ? Icons.arrow_forward : Icons.arrow_back,
                    size: 14,
                    color: isSent ? Colors.blue : Colors.green,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      msg.text ?? '',
                      style: const TextStyle(fontSize: 14),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _viewFullConversation(String fingerprint) {
    // Navigate back to chat root with this conversation selected
    Navigator.of(context).pop(fingerprint);
  }
}
