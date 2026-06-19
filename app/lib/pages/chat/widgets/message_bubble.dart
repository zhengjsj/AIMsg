import 'package:flutter/material.dart';

import '../../../model/chat/chat_message.dart';
import '../../../model/chat/chat_message_type.dart';
import '../theme/aimsg_theme.dart';

class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isMine;
  final String? displayName;
  final VoidCallback? onDelete;

  const MessageBubble({
    super.key,
    required this.message,
    required this.isMine,
    this.displayName,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isMine ? AiMsgColors.bubbleSelf : AiMsgColors.bubblePeer;
    final align = isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final time = _formatTime(message.timestamp);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AiMsgSpacing.md,
        vertical: AiMsgSpacing.xs,
      ),
      child: Column(
        crossAxisAlignment: align,
        children: [
          Row(
            mainAxisAlignment:
                isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!isMine) ...[
                _BubbleTail(direction: BubbleTailDirection.left),
                const SizedBox(width: 0),
              ],
              Flexible(
                child: GestureDetector(
                  onLongPress: () => _showContextMenu(context),
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 380),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(AiMsgRadius.card),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 2,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    child: _buildContent(context),
                  ),
                ),
              ),
              if (isMine) ...[
                _BubbleTail(direction: BubbleTailDirection.right),
              ],
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2, right: 4, left: 4),
            child: Text(
              time,
              style: const TextStyle(
                color: AiMsgColors.textSecondary,
                fontSize: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showContextMenu(BuildContext context) {
    if (!isMine) return;

    showMenu(
      context: context,
      position: const RelativeRect.fromLTRB(100, 100, 0, 0),
      items: [
        PopupMenuItem(
          onTap: onDelete,
          child: const Row(
            children: [
              Icon(Icons.delete_outline, size: 18),
              SizedBox(width: 8),
              Text('删除'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildContent(BuildContext context) {
    switch (message.type) {
      case ChatMessageType.text:
        return SelectableText(
          message.text ?? '',
          style: const TextStyle(
            color: AiMsgColors.textPrimary,
            fontSize: 14,
            height: 1.4,
          ),
        );
      case ChatMessageType.image:
        return _buildImageContent();
      case ChatMessageType.file:
        return _buildFileContent();
      case ChatMessageType.system:
        return Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.05),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            message.text ?? '[系统消息]',
            style: const TextStyle(
              color: AiMsgColors.textSecondary,
              fontSize: 12,
              fontStyle: FontStyle.italic,
            ),
          ),
        );
    }
  }

  Widget _buildImageContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Container(
            width: 200,
            height: 200,
            color: Colors.black12,
            child: const Icon(Icons.image, size: 48, color: Colors.black45),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          message.text ?? '[图片]',
          style: const TextStyle(color: AiMsgColors.textSecondary, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildFileContent() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.insert_drive_file, color: AiMsgColors.primary),
        const SizedBox(width: 8),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                message.text ?? '[文件]',
                style: const TextStyle(
                  color: AiMsgColors.textPrimary,
                  fontSize: 13,
                ),
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                '点击保存',
                style: const TextStyle(
                  color: AiMsgColors.textSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _formatTime(int ts) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ts);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.hour)}:${two(dt.minute)}';
  }
}

enum BubbleTailDirection { left, right }

class _BubbleTail extends StatelessWidget {
  final BubbleTailDirection direction;
  const _BubbleTail({required this.direction});

  @override
  Widget build(BuildContext context) {
    final isMine = direction == BubbleTailDirection.right;
    return CustomPaint(
      size: const Size(8, 12),
      painter: _TailPainter(isMine: isMine),
    );
  }
}

class _TailPainter extends CustomPainter {
  final bool isMine;
  const _TailPainter({required this.isMine});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = isMine ? AiMsgColors.bubbleSelf : AiMsgColors.bubblePeer
      ..style = PaintingStyle.fill;
    final path = Path();
    if (isMine) {
      path.moveTo(0, 4);
      path.lineTo(size.width, 0);
      path.lineTo(size.width, size.height);
    } else {
      path.moveTo(size.width, 4);
      path.lineTo(0, 0);
      path.lineTo(0, size.height);
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
