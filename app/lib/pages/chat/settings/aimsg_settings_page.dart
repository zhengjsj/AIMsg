import 'dart:io';

import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'package:localsend_app/pages/chat/file_manager_page.dart';
import 'package:localsend_app/pages/chat/settings/chat_history_page.dart';
import 'package:localsend_app/pages/chat/theme/aimsg_theme.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/native/autostart_helper.dart';
import 'package:localsend_app/util/native/pick_directory_path.dart';
import 'package:refena_flutter/refena_flutter.dart';

class AiMsgSettingsPage extends StatefulWidget {
  final String? currentAlias;
  final ValueChanged<String>? onAliasChanged;
  final String? currentAvatarPath;

  const AiMsgSettingsPage({
    super.key,
    this.currentAlias,
    this.onAliasChanged,
    this.currentAvatarPath,
  });

  @override
  State<AiMsgSettingsPage> createState() => _AiMsgSettingsPageState();
}

class _AiMsgSettingsPageState extends State<AiMsgSettingsPage> with Refena {
  late final TextEditingController _aliasController;
  String? _avatarPath;
  bool _autoReceive = false;
  bool _notificationEnabled = true;
  bool _soundEnabled = true;
  bool _autoStart = false;
  String? _receiveDir;

  @override
  void initState() {
    super.initState();
    _aliasController = TextEditingController(text: widget.currentAlias ?? '');
    _avatarPath = widget.currentAvatarPath;
    _loadSettings();
  }

  @override
  void dispose() {
    _aliasController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final persistence = ref.read(persistenceProvider);
    setState(() {
      _autoReceive = persistence.isAiMsgAutoReceive();
      _notificationEnabled = persistence.isAiMsgNotificationEnabled();
      _soundEnabled = persistence.isAiMsgSoundEnabled();
      _autoStart = persistence.isAiMsgAutoStart();
      _receiveDir = persistence.getAiMsgReceiveDir();
    });
  }

  Future<void> _pickAvatar() async {
    const XTypeGroup imageGroup = XTypeGroup(
      label: 'Images',
      extensions: <String>['jpg', 'jpeg', 'png', 'gif', 'bmp'],
    );
    final XFile? file = await openFile(acceptedTypeGroups: [imageGroup]);
    if (file == null) return;

    final persistence = ref.read(persistenceProvider);
    await persistence.setAiMsgAvatarPath(file.path);

    setState(() => _avatarPath = file.path);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('头像已更新')),
      );
    }
  }

  Future<void> _pickReceiveDir() async {
    final dir = await pickDirectoryPath();
    if (dir == null || dir.isEmpty) return;

    final persistence = ref.read(persistenceProvider);
    await persistence.setAiMsgReceiveDir(dir);
    setState(() => _receiveDir = dir);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('接收目录已更新')),
      );
    }
  }

  Future<void> _setAutoReceive(bool value) async {
    final persistence = ref.read(persistenceProvider);
    await persistence.setAiMsgAutoReceive(value);
    setState(() => _autoReceive = value);
  }

  Future<void> _setNotificationEnabled(bool value) async {
    final persistence = ref.read(persistenceProvider);
    await persistence.setAiMsgNotificationEnabled(value);
    setState(() => _notificationEnabled = value);
  }

  Future<void> _setSoundEnabled(bool value) async {
    final persistence = ref.read(persistenceProvider);
    await persistence.setAiMsgSoundEnabled(value);
    setState(() => _soundEnabled = value);
  }

  Future<void> _setAutoStart(bool value) async {
    final persistence = ref.read(persistenceProvider);
    await persistence.setAiMsgAutoStart(value);
    setState(() => _autoStart = value);

    // Enable/disable system auto-start
    if (value) {
      await enableAutoStart(startHidden: false);
    } else {
      await disableAutoStart();
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(value ? '已设置开机自启' : '已取消开机自启')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        children: [
          _sectionTitle('个人资料'),
          _card(
            child: Column(
              children: [
                GestureDetector(
                  onTap: _pickAvatar,
                  child: Row(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AiMsgColors.primary.withOpacity(0.1),
                          border: Border.all(
                            color: AiMsgColors.primary.withOpacity(0.3),
                            width: 2,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: _avatarPath != null && _avatarPath!.isNotEmpty
                            ? ClipOval(
                                child: Image.file(
                                  File(_avatarPath!),
                                  width: 60,
                                  height: 60,
                                  fit: BoxFit.cover,
                                ),
                              )
                            : Icon(
                                Icons.person,
                                size: 30,
                                color: AiMsgColors.primary,
                              ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('头像'),
                            const SizedBox(height: 4),
                            Text(
                              _avatarPath != null && _avatarPath!.isNotEmpty
                                  ? '已设置自定义头像'
                                  : '点击更换头像',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AiMsgColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, size: 18, color: AiMsgColors.textSecondary),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _aliasController,
                  decoration: const InputDecoration(
                    labelText: '昵称',
                    hintText: '请输入昵称',
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    onPressed: () {
                      final newAlias = _aliasController.text.trim();
                      widget.onAliasChanged?.call(newAlias);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('已保存')),
                      );
                      Navigator.of(context).pop(newAlias);
                    },
                    child: const Text('保存'),
                  ),
                ),
              ],
            ),
          ),
          _sectionTitle('通用'),
          _card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.folder_outlined, color: AiMsgColors.primary),
                  title: const Text('文件默认接收目录'),
                  subtitle: Text(_receiveDir ?? '使用系统默认'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _pickReceiveDir,
                ),
                SwitchListTile(
                  title: const Text('自动接收文件'),
                  subtitle: const Text('接收文件时自动保存'),
                  value: _autoReceive,
                  onChanged: (v) => _setAutoReceive(v),
                ),
                SwitchListTile(
                  title: const Text('开机自启动'),
                  subtitle: const Text('系统启动时自动运行'),
                  value: _autoStart,
                  onChanged: (v) => _setAutoStart(v),
                ),
              ],
            ),
          ),
          _sectionTitle('消息提醒'),
          _card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('新消息提醒'),
                  subtitle: const Text('收到新消息时显示通知'),
                  value: _notificationEnabled,
                  onChanged: (v) => _setNotificationEnabled(v),
                ),
                SwitchListTile(
                  title: const Text('声音提示'),
                  subtitle: const Text('消息提醒音效'),
                  value: _soundEnabled,
                  onChanged: (v) => _setSoundEnabled(v),
                ),
                ListTile(
                  leading: const Icon(Icons.history, color: AiMsgColors.primary),
                  title: const Text('聊天记录'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const ChatHistoryPage(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          _sectionTitle('文件管理'),
          _card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.download_outlined, color: AiMsgColors.primary),
                  title: const Text('已接收文件'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const FileManagerPage(type: FileManagerType.received),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.upload_outlined, color: AiMsgColors.primary),
                  title: const Text('已发送文件'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const FileManagerPage(type: FileManagerType.sent),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          _sectionTitle('网络'),
          _card(
            child: Column(
              children: const [
                ListTile(
                  leading: Icon(Icons.lan, color: AiMsgColors.primary),
                  title: Text('服务端口'),
                  trailing: Text('53318'),
                ),
                ListTile(
                  leading: Icon(Icons.wifi_find, color: AiMsgColors.primary),
                  title: Text('自动发现'),
                  trailing: Text('开启'),
                ),
              ],
            ),
          ),
          _sectionTitle('关于'),
          _card(
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.info_outline, color: AiMsgColors.primary),
                  title: Text('版本'),
                  trailing: Text('1.0.0'),
                ),
                ListTile(
                  leading: Icon(Icons.code, color: AiMsgColors.primary),
                  title: Text('基于 LocalSend'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {},
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AiMsgSpacing.lg,
        AiMsgSpacing.md,
        AiMsgSpacing.lg,
        AiMsgSpacing.xs,
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          color: AiMsgColors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AiMsgSpacing.md,
        vertical: AiMsgSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AiMsgColors.card,
        borderRadius: BorderRadius.circular(AiMsgRadius.card),
      ),
      child: child,
    );
  }
}
