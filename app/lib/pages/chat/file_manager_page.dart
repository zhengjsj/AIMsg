import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:localsend_app/model/chat/chat_message.dart';
import 'package:localsend_app/model/chat/chat_message_type.dart';
import 'package:localsend_app/model/chat/contact.dart';
import 'package:localsend_app/pages/chat/theme/aimsg_theme.dart';
import 'package:localsend_app/provider/chat/chat_service_provider.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:intl/intl.dart';

enum FileManagerType { sent, received }

class FileManagerPage extends StatefulWidget {
  final FileManagerType type;

  const FileManagerPage({super.key, required this.type});

  @override
  State<FileManagerPage> createState() => _FileManagerPageState();
}

class _FileManagerPageState extends State<FileManagerPage> with Refena {
  final Map<String, Contact> _contactsCache = {};

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    final db = ref.read(chatDbProvider);
    final contacts = await db.listContacts();
    if (!mounted) return;
    setState(() {
      _contactsCache.clear();
      for (final c in contacts) {
        _contactsCache[c.fingerprint] = c;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isSent = widget.type == FileManagerType.sent;

    return Scaffold(
      appBar: AppBar(
        title: Text(isSent ? '已发送文件' : '已接收文件'),
        backgroundColor: AiMsgColors.card,
      ),
      backgroundColor: AiMsgColors.background,
      body: FutureBuilder<List<ChatMessage>>(
        future: _loadFiles(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final files = snapshot.data ?? [];
          if (files.isEmpty) {
            return _buildEmptyState();
          }
          return ListView.builder(
            itemCount: files.length,
            itemBuilder: (context, index) {
              final msg = files[index];
              return _buildFileTile(msg);
            },
          );
        },
      ),
    );
  }

  Future<List<ChatMessage>> _loadFiles() async {
    final db = ref.read(chatDbProvider);
    final isSent = widget.type == FileManagerType.sent;
    return db.listFileMessages(
      sentOnly: isSent,
      receivedOnly: !isSent,
    );
  }

  Widget _buildFileTile(ChatMessage msg) {
    final contact = _contactsCache[msg.conversationFp];
    final displayName = contact?.alias ?? contact?.displayName ?? msg.conversationFp;
    final isSent = msg.senderFp == msg.conversationFp;
    final fileName = msg.text ?? (msg.type == ChatMessageType.image ? '图片' : '文件');

    // Parse fileRef to get file path and size
    String? filePath;
    int? fileSize;
    if (msg.fileRef != null) {
      try {
        final ref = jsonDecode(msg.fileRef!) as Map<String, dynamic>?;
        if (ref != null) {
          filePath = ref['path'] as String?;
          fileSize = ref['size'] as int?;
        }
      } catch (_) {}
    }

    final fileExists = filePath != null && File(filePath).existsSync();
    final formattedSize = fileSize != null ? _formatFileSize(fileSize) : '';
    final formattedDate = DateFormat('yyyy-MM-dd HH:mm')
        .format(DateTime.fromMillisecondsSinceEpoch(msg.timestamp));

    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: AiMsgSpacing.md,
        vertical: AiMsgSpacing.xs,
      ),
      child: ListTile(
        leading: Icon(
          msg.type == ChatMessageType.image ? Icons.image : Icons.insert_drive_file,
          color: AiMsgColors.primary,
        ),
        title: Text(
          fileName,
          style: const TextStyle(fontWeight: FontWeight.w500),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isSent ? '发送给: $displayName' : '来自: $displayName',
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Text(
                  formattedSize,
                  style: const TextStyle(fontSize: 11, color: AiMsgColors.textSecondary),
                ),
                const SizedBox(width: 8),
                Text(
                  formattedDate,
                  style: const TextStyle(fontSize: 11, color: AiMsgColors.textSecondary),
                ),
              ],
            ),
          ],
        ),
        trailing: fileExists
            ? IconButton(
                icon: const Icon(Icons.folder_open, size: 20),
                onPressed: () => _openFile(filePath),
                tooltip: '打开文件',
              )
            : const Icon(
                Icons.help_outline,
                size: 20,
                color: AiMsgColors.textSecondary,
              ),
        onLongPress: () => _showOptions(msg, filePath, fileExists),
      ),
    );
  }

  Widget _buildEmptyState() {
    final isSent = widget.type == FileManagerType.sent;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isSent ? Icons.upload_outlined : Icons.download_outlined,
            size: 64,
            color: AiMsgColors.textSecondary.withOpacity(0.3),
          ),
          const SizedBox(height: AiMsgSpacing.md),
          Text(
            isSent ? '还没有已发送的文件' : '还没有已接收的文件',
            style: TextStyle(
              color: AiMsgColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: AiMsgSpacing.sm),
          Text(
            '发送的文件会显示在这里',
            style: TextStyle(
              color: AiMsgColors.textSecondary,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  void _openFile(String? path) {
    if (path == null) return;
    try {
      Process.run('start', ['<file>', path], runInShell: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('无法打开文件: $e')),
        );
      }
    }
  }

  void _showOptions(ChatMessage msg, String? path, bool fileExists) {
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('消息详情'),
              onTap: () {
                Navigator.pop(context);
                _showDetails(msg);
              },
            ),
            if (fileExists && path != null)
              ListTile(
                leading: const Icon(Icons.folder_open),
                title: const Text('打开文件'),
                onTap: () {
                  Navigator.pop(context);
                  _openFile(path);
                },
              ),
            if (fileExists && path != null)
              ListTile(
                leading: const Icon(Icons.folder),
                title: const Text('打开所在文件夹'),
                onTap: () {
                  Navigator.pop(context);
                  _openFolder(path);
                },
              ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text('删除记录', style: TextStyle(color: Colors.red)),
              onTap: () async {
                Navigator.pop(context);
                await _deleteMessage(msg);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showDetails(ChatMessage msg) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('文件消息详情'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _detailRow('消息ID', msg.id),
              _detailRow('类型', msg.type == ChatMessageType.image ? '图片' : '文件'),
              _detailRow('文件名', msg.text ?? '-'),
              if (msg.fileRef != null) _detailRow('文件引用', msg.fileRef!),
              _detailRow('发送时间',
                  DateFormat('yyyy-MM-dd HH:mm:ss').format(
                      DateTime.fromMillisecondsSinceEpoch(msg.timestamp))),
              _detailRow('状态', _statusText(msg.status)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  String _statusText(MessageStatus status) {
    switch (status) {
      case MessageStatus.sending:
        return '发送中';
      case MessageStatus.sent:
        return '已发送';
      case MessageStatus.delivered:
        return '已送达';
      case MessageStatus.failed:
        return '发送失败';
    }
  }

  void _openFolder(String path) {
    final file = File(path);
    final directory = file.parent.path;
    try {
      Process.run('explorer', [directory]);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('无法打开文件夹: $e')),
        );
      }
    }
  }

  Future<void> _deleteMessage(ChatMessage msg) async {
    final db = ref.read(chatDbProvider);
    await db.deleteMessage(msg.id);
    setState(() {});
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已删除记录')),
      );
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}
