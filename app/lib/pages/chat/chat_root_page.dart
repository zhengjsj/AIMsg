import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'package:localsend_app/model/chat/chat_message.dart';
import 'package:localsend_app/model/chat/chat_message_type.dart';
import 'package:localsend_app/model/chat/contact.dart';
import 'package:localsend_app/model/chat/conversation.dart';
import 'package:localsend_app/pages/chat/device_discovery_page.dart';
import 'package:localsend_app/pages/chat/settings/aimsg_settings_page.dart';
import 'package:localsend_app/pages/chat/theme/aimsg_theme.dart';
import 'package:localsend_app/pages/chat/widgets/chat_pane_widget.dart';
import 'package:localsend_app/pages/chat/widgets/empty_pane_widget.dart';
import 'package:localsend_app/pages/chat/widgets/sidebar_widget.dart';
import 'package:localsend_app/provider/chat/chat_service_provider.dart';
import 'package:localsend_app/provider/chat/db/chat_database.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/service/chat/chat_service.dart';
import 'package:localsend_app/util/native/pick_directory_path.dart';
import 'package:path/path.dart' as path;
import 'package:refena_flutter/refena_flutter.dart';

class ChatRootPage extends StatefulWidget {
  final String selfFingerprint;
  final String selfAlias;
  final int selfPort;

  const ChatRootPage({
    super.key,
    required this.selfFingerprint,
    required this.selfAlias,
    required this.selfPort,
  });

  @override
  State<ChatRootPage> createState() => _ChatRootPageState();
}

class _ChatRootPageState extends State<ChatRootPage> with Refena {
  late final TextEditingController _searchController;
  StreamSubscription<void>? _dbSub;
  String _query = '';
  String? _selectedFp;
  final Map<String, Contact> _contactsCache = {};
  final Map<String, List<dynamic>> _messagesCache = {};
  String? _avatarPath;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _searchController.addListener(() {
      setState(() => _query = _searchController.text.trim());
    });

    ensureRef((ref) async {
      final db = ref.read(chatDbProvider);
      final persistence = ref.read(persistenceProvider);
      _avatarPath = persistence.getAiMsgAvatarPath();
      _dbSub = db.changes.listen((_) {
        if (mounted) setState(() {});
      });
      await _refreshContacts(db);
    });
  }

  @override
  void dispose() {
    _dbSub?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refreshContacts(ChatDatabase db) async {
    final list = await db.listContacts();
    if (!mounted) return;
    setState(() {
      _contactsCache.clear();
      for (final c in list) {
        _contactsCache[c.fingerprint] = c;
      }
    });
  }

  Future<void> _onSend(String text) async {
    final fp = _selectedFp;
    if (fp == null) return;
    final service = context.read(chatServiceProvider);
    if (service == null) return;
    await service.sendText(fp, text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          _buildSidebar(),
          const VerticalDivider(width: 1),
          Expanded(child: _buildChatArea()),
        ],
      ),
    );
  }

  Widget _buildSidebar() {
    final db = context.watch(chatDbProvider);
    return FutureBuilder<List<Conversation>>(
      future: db.listConversations(),
      builder: (context, snapshot) {
        final all = snapshot.data ?? const <Conversation>[];
        final list = _query.isEmpty
            ? all
            : all.where((c) {
                final contact = _contactsCache[c.fingerprint];
                final name =
                    contact?.displayName ?? contact?.alias ?? c.fingerprint;
                return name.toLowerCase().contains(_query.toLowerCase()) ||
                    (contact?.ip ?? '').contains(_query);
              }).toList();
        return SidebarWidget(
          selfAlias: widget.selfAlias,
          selfFingerprint: widget.selfFingerprint,
          selfAvatarSeed: widget.selfFingerprint.hashCode,
          customAvatarPath: _avatarPath,
          conversations: list,
          contactByFp: _contactsCache,
          selectedFingerprint: _selectedFp,
          onConversationTap: (fp) async {
            setState(() => _selectedFp = fp);
            await db.markRead(fp);
            await _refreshContacts(db);
            _pullMissedMessages(fp);
          },
          onOpenDiscovery: () => _openDiscovery(),
          onOpenSettings: () => _openSettings(),
          searchController: _searchController,
        );
      },
    );
  }

  Widget _buildChatArea() {
    final fp = _selectedFp;
    if (fp == null) {
      return EmptyPaneWidget(onOpenDiscovery: _openDiscovery);
    }
    final db = context.watch(chatDbProvider);
    final contact = _contactsCache[fp];
    return FutureBuilder<List>(
      future: db.listMessages(fp, limit: 200),
      builder: (context, snapshot) {
        final messages = snapshot.data ?? const <dynamic>[];
        return ChatPaneWidget(
          peerFingerprint: fp,
          contact: contact,
          messages: messages.cast(),
          online: contact != null,
          onSend: _onSend,
          onPickFile: () => _pickFile(fp),
          onPickFolder: () => _pickFolder(fp),
          onPickImage: () => _pickImage(fp),
          onDeleteMessage: (msg) => _deleteMessage(fp, msg),
          selfFingerprint: widget.selfFingerprint,
        );
      },
    );
  }

  Future<void> _pullMissedMessages(String fp) async {
    final service = context.read(chatServiceProvider);
    final db = context.read(chatDbProvider);
    final contact = await db.getContact(fp);
    if (service == null || contact == null) return;

    try {
      await service.pullMissed(fp, contact);
      setState(() {});
    } catch (e) {
      debugPrint('Pull missed messages failed: $e');
    }
  }

  Future<void> _openDiscovery() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DeviceDiscoveryPage(
          selfFingerprint: widget.selfFingerprint,
        ),
      ),
    );
  }

  Future<void> _openSettings() async {
    final persistence = context.read(persistenceProvider);
    final saved = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => AiMsgSettingsPage(
          currentAlias: widget.selfAlias,
          currentAvatarPath: _avatarPath,
          onAliasChanged: (alias) async {
            await persistence.setAiMsgAlias(alias);
          },
        ),
      ),
    );
    if (saved != null && saved != widget.selfAlias && mounted) {
      // Force rebuild so the sidebar picks up the new alias.
      setState(() {});
    }
    if (mounted) {
      _avatarPath = persistence.getAiMsgAvatarPath();
      setState(() {});
    }
  }

  void _pickFile(String fp) async {
    final service = context.read(chatServiceProvider);
    if (service == null) {
      _showError('服务未就绪');
      return;
    }

    try {
      const XTypeGroup typeGroup = XTypeGroup(
        label: 'Files',
        extensions: <String>[
          'pdf', 'doc', 'docx', 'txt', 'xls', 'xlsx', 'ppt', 'pptx',
          'zip', 'rar', '7z', 'tar', 'gz',
          'mp3', 'wav', 'flac', 'aac',
          'mp4', 'avi', 'mov', 'mkv',
        ],
      );
      final XFile? file = await openFile(acceptedTypeGroups: [typeGroup]);
      if (file == null) return;

      final fileSize = await File(file.path).length();
      final fileName = path.basename(file.path);

      await service.sendFile(
        peerFp: fp,
        fileName: fileName,
        fileSize: fileSize,
        filePath: file.path,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已发送: $fileName')),
        );
      }
    } catch (e) {
      _showError('选择文件失败: $e');
    }
  }

  void _pickImage(String fp) async {
    final service = context.read(chatServiceProvider);
    if (service == null) {
      _showError('服务未就绪');
      return;
    }

    try {
      const XTypeGroup imageGroup = XTypeGroup(
        label: 'Images',
        extensions: <String>['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp'],
      );
      final XFile? file = await openFile(acceptedTypeGroups: [imageGroup]);
      if (file == null) return;

      final fileSize = await File(file.path).length();
      final fileName = path.basename(file.path);

      await service.sendFile(
        peerFp: fp,
        fileName: fileName,
        fileSize: fileSize,
        filePath: file.path,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已发送: $fileName')),
        );
      }
    } catch (e) {
      _showError('选择图片失败: $e');
    }
  }

  void _pickFolder(String fp) async {
    final service = context.read(chatServiceProvider);
    if (service == null) {
      _showError('服务未就绪');
      return;
    }

    try {
      final folderPath = await pickDirectoryPath();
      if (folderPath == null || folderPath.isEmpty) return;

      final folder = Directory(folderPath);
      if (!await folder.exists()) {
        _showError('文件夹不存在');
        return;
      }

      // List all files in the folder
      final files = folder.listSync(recursive: true).whereType<File>().toList();
      if (files.isEmpty) {
        _showError('文件夹为空');
        return;
      }

      if (mounted) {
        // Show confirmation dialog
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('发送文件夹'),
            content: Text('确定要发送 ${files.length} 个文件吗?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('取消'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('确定'),
              ),
            ],
          ),
        );

        if (confirmed != true) return;

        // Send each file
        int sentCount = 0;
        int failCount = 0;
        for (final file in files) {
          try {
            final fileSize = await file.length();
            final fileName = folderPath == file.parent.path
                ? path.basename(file.path)
                : '${file.parent.path.substring(folderPath.length + 1)}\\${path.basename(file.path)}';
            await service.sendFile(
              peerFp: fp,
              fileName: fileName,
              fileSize: fileSize,
              filePath: file.path,
            );
            sentCount++;
          } catch (e) {
            debugPrint('Failed to send file: $e');
            failCount++;
          }
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('已发送 $sentCount 个文件${failCount > 0 ? ', 失败 $failCount 个' : ''}'),
            ),
          );
        }
      }
    } catch (e) {
      _showError('选择文件夹失败: $e');
    }
  }

  void _showError(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _deleteMessage(String fp, ChatMessage msg) async {
    final db = context.read(chatDbProvider);
    await db.deleteMessage(msg.id);
    setState(() {});
  }
}
