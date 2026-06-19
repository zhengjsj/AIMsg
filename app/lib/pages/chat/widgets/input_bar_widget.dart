import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/aimsg_theme.dart';

class InputBarWidget extends StatefulWidget {
  final ValueChanged<String> onSend;
  final VoidCallback? onPickFile;
  final VoidCallback? onPickFolder;
  final VoidCallback? onPickImage;
  final bool enabled;

  const InputBarWidget({
    super.key,
    required this.onSend,
    this.onPickFile,
    this.onPickFolder,
    this.onPickImage,
    this.enabled = true,
  });

  @override
  State<InputBarWidget> createState() => _InputBarWidgetState();
}

class _InputBarWidgetState extends State<InputBarWidget> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _hasText = false;
  double _inputHeight = 36.0; // 初始单行高度

  static const double _minHeight = 36.0; // 最小高度（单行）
  static const double _maxHeight = 120.0; // 最大高度（约4-5行）

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      final has = _controller.text.trim().isNotEmpty;
      if (has != _hasText) setState(() => _hasText = has);
      _updateHeight();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _updateHeight() {
    // 根据文本内容动态计算高度
    final text = _controller.text;
    if (text.isEmpty) {
      setState(() => _inputHeight = _minHeight);
      return;
    }

    // 估算行数（每行约 16px 字体 + 8px padding = 24px）
    final lines = (text.length / 50).ceil().clamp(1, 5);
    final newHeight = (_minHeight - 12) + (lines - 1) * 24.0;
    setState(() => _inputHeight = newHeight.clamp(_minHeight, _maxHeight));
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    widget.onSend(text);
    _controller.clear();
    setState(() => _inputHeight = _minHeight);
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AiMsgColors.card,
        border: Border(
          top: BorderSide(color: Colors.black.withOpacity(0.05)),
        ),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AiMsgSpacing.md,
        vertical: AiMsgSpacing.sm,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 工具栏
          Row(
            children: [
              _iconButton(
                icon: Icons.emoji_emotions_outlined,
                onTap: () {},
              ),
              const SizedBox(width: 4),
              if (widget.onPickImage != null)
                _iconButton(
                  icon: Icons.image_outlined,
                  onTap: widget.enabled ? widget.onPickImage : null,
                ),
              const SizedBox(width: 4),
              if (widget.onPickFile != null || widget.onPickFolder != null)
                _iconButton(
                  icon: Icons.folder_outlined,
                  onTap: widget.enabled ? () => _showFileMenu(context) : null,
                ),
              const SizedBox(width: 4),
              _iconButton(
                icon: Icons.link,
                onTap: () {},
              ),
            ],
          ),
          const SizedBox(height: 8),
          // 输入区域
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Container(
                  constraints: BoxConstraints(
                    minHeight: _minHeight,
                    maxHeight: _maxHeight,
                  ),
                  decoration: BoxDecoration(
                    color: widget.enabled
                        ? Colors.white
                        : Colors.grey.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: Colors.grey.withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    enabled: widget.enabled,
                    maxLines: null,
                    minLines: 1,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                    style: const TextStyle(fontSize: 15, height: 1.4),
                    onSubmitted: (_) => _send(),
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(2000),
                    ],
                    decoration: InputDecoration(
                      hintText: widget.enabled ? '输入消息...' : '对方不在线',
                      hintStyle: const TextStyle(
                        color: AiMsgColors.textSecondary,
                        fontSize: 15,
                      ),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                      isDense: true,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // 发送按钮
              Container(
                height: 40,
                constraints: const BoxConstraints(minWidth: 70),
                child: ElevatedButton(
                  onPressed: widget.enabled && _hasText ? _send : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AiMsgColors.primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AiMsgColors.primary.withOpacity(0.5),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  child: const Text(
                    '发送',
                    style: TextStyle(fontSize: 15),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  void _showFileMenu(BuildContext context) {
    final hasFile = widget.onPickFile != null;
    final hasFolder = widget.onPickFolder != null;

    if (hasFile && !hasFolder) {
      widget.onPickFile?.call();
      return;
    }
    if (!hasFile && hasFolder) {
      widget.onPickFolder?.call();
      return;
    }

    // Show menu if both options are available
    showMenu(
      context: context,
      position: const RelativeRect.fromLTRB(60, 200, 0, 0),
      items: [
        if (hasFile)
          const PopupMenuItem(
            value: 'file',
            child: Row(
              children: [
                Icon(Icons.insert_drive_file_outlined),
                SizedBox(width: 8),
                Text('发送文件'),
              ],
            ),
          ),
        if (hasFolder)
          const PopupMenuItem(
            value: 'folder',
            child: Row(
              children: [
                Icon(Icons.folder_outlined),
                SizedBox(width: 8),
                Text('发送文件夹'),
              ],
            ),
          ),
      ],
    ).then((value) {
      if (value == 'file') {
        widget.onPickFile?.call();
      } else if (value == 'folder') {
        widget.onPickFolder?.call();
      }
    });
  }

  Widget _iconButton({
    required IconData icon,
    VoidCallback? onTap,
  }) {
    final isDisabled = onTap == null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(
          icon,
          size: 24,
          color: isDisabled
              ? AiMsgColors.textSecondary.withOpacity(0.4)
              : AiMsgColors.textSecondary,
        ),
      ),
    );
  }
}
