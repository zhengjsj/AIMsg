import 'package:flutter/material.dart';

import '../../../model/chat/chat_message.dart';
import '../../../model/chat/contact.dart';
import '../theme/aimsg_theme.dart';
import 'input_bar_widget.dart';
import 'message_bubble.dart';

class ChatPaneWidget extends StatefulWidget {
  final String peerFingerprint;
  final Contact? contact;
  final List<ChatMessage> messages;
  final bool online;
  final ValueChanged<String> onSend;
  final VoidCallback? onPickFile;
  final VoidCallback? onPickFolder;
  final VoidCallback? onPickImage;
  final VoidCallback? onClearConversation;
  final VoidCallback? onShowInfo;
  final Function(ChatMessage)? onDeleteMessage;
  final String selfFingerprint;

  const ChatPaneWidget({
    super.key,
    required this.peerFingerprint,
    required this.contact,
    required this.messages,
    required this.online,
    required this.onSend,
    this.onPickFile,
    this.onPickFolder,
    this.onPickImage,
    this.onClearConversation,
    this.onShowInfo,
    this.onDeleteMessage,
    required this.selfFingerprint,
  });

  @override
  State<ChatPaneWidget> createState() => _ChatPaneWidgetState();
}

class _ChatPaneWidgetState extends State<ChatPaneWidget> {
  final ScrollController _controller = ScrollController();

  @override
  void didUpdateWidget(covariant ChatPaneWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.messages.length != widget.messages.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_controller.hasClients) {
          _controller.jumpTo(_controller.position.maxScrollExtent);
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildHeader(),
        Expanded(
          child: Container(
            color: AiMsgColors.background,
            child: widget.messages.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
                    controller: _controller,
                    padding: const EdgeInsets.symmetric(
                      vertical: AiMsgSpacing.md,
                    ),
                    itemCount: widget.messages.length,
                    itemBuilder: (context, index) {
                      final msg = widget.messages[index];
                      return MessageBubble(
                        message: msg,
                        isMine: msg.senderFp == widget.selfFingerprint,
                        displayName: widget.contact?.displayName,
                        onDelete: () => widget.onDeleteMessage?.call(msg),
                      );
                    },
                  ),
          ),
        ),
        InputBarWidget(
          onSend: widget.onSend,
          onPickFile: widget.onPickFile,
          onPickFolder: widget.onPickFolder,
          onPickImage: widget.onPickImage,
          enabled: widget.online,
        ),
      ],
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AiMsgSpacing.lg,
        vertical: AiMsgSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AiMsgColors.card,
        border: Border(
          bottom: BorderSide(color: Colors.black.withOpacity(0.05)),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.contact?.displayName ??
                      widget.contact?.alias ??
                      '未知设备',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(
                      Icons.circle,
                      size: 8,
                      color:
                          widget.online ? AiMsgColors.online : AiMsgColors.offline,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      widget.online
                          ? (widget.contact != null
                              ? '在线 · ${widget.contact!.ip}'
                              : '在线')
                          : '离线',
                      style: TextStyle(
                        fontSize: 12,
                        color: widget.online
                            ? AiMsgColors.online
                            : AiMsgColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (widget.onShowInfo != null)
            IconButton(
              icon: const Icon(Icons.info_outline, size: 20),
              onPressed: widget.onShowInfo,
              tooltip: '设备详情',
            ),
          if (widget.onClearConversation != null)
            IconButton(
              icon: const Icon(Icons.cleaning_services_outlined, size: 20),
              onPressed: widget.onClearConversation,
              tooltip: '清空会话',
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.chat_bubble_outline,
            size: 64,
            color: AiMsgColors.textSecondary.withOpacity(0.3),
          ),
          const SizedBox(height: AiMsgSpacing.md),
          const Text(
            '开始聊天吧',
            style: TextStyle(
              color: AiMsgColors.textSecondary,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
