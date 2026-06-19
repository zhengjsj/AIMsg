import 'dart:async';

import 'package:flutter/material.dart';
import 'package:localsend_app/model/chat/contact.dart';
import 'package:localsend_app/model/chat/conversation.dart';
import 'package:localsend_app/pages/chat/theme/aimsg_theme.dart';
import 'package:localsend_app/pages/chat/widgets/avatar_widget.dart';
import 'package:localsend_app/provider/chat/chat_service_provider.dart';
import 'package:localsend_app/provider/chat/db/chat_database.dart';
import 'package:refena_flutter/refena_flutter.dart';

class DeviceDiscoveryPage extends StatefulWidget {
  final String selfFingerprint;

  const DeviceDiscoveryPage({super.key, required this.selfFingerprint});

  @override
  State<DeviceDiscoveryPage> createState() => _DeviceDiscoveryPageState();
}

class _DeviceDiscoveryPageState extends State<DeviceDiscoveryPage> with Refena {
  final TextEditingController _ipController = TextEditingController();
  StreamSubscription<void>? _dbSub;

  @override
  void initState() {
    super.initState();
    ensureRef((ref) {
      final db = ref.read(chatDbProvider);
      _dbSub = db.changes.listen((_) {
        if (mounted) setState(() {});
      });
    });
  }

  @override
  void dispose() {
    _dbSub?.cancel();
    _ipController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = context.watch(chatDbProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('设备发现'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: '触发广播',
            onPressed: _triggerBroadcast,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(AiMsgSpacing.md),
            color: AiMsgColors.primary.withOpacity(0.08),
            child: const Row(
              children: [
                Icon(Icons.wifi_tethering, color: AiMsgColors.primary),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '正在监听局域网...',
                    style: TextStyle(
                      fontSize: 13,
                      color: AiMsgColors.primaryDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Contact>>(
              future: db.listContacts(),
              builder: (context, snapshot) {
                final list = snapshot.data ?? const <Contact>[];
                final others = list
                    .where((c) => c.fingerprint != widget.selfFingerprint)
                    .toList();
                if (others.isEmpty) {
                  return _buildEmpty();
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(AiMsgSpacing.md),
                  itemCount: others.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final c = others[index];
                    return _buildContactCard(c);
                  },
                );
              },
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(AiMsgSpacing.md),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ipController,
                    decoration: const InputDecoration(
                      hintText: '手动输入IP: 192.168.1.x',
                      isDense: true,
                    ),
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _addManually,
                  child: const Text('添加'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.wifi_find,
            size: 64,
            color: AiMsgColors.textSecondary.withOpacity(0.3),
          ),
          const SizedBox(height: AiMsgSpacing.md),
          const Text(
            '尚未发现其他设备',
            style: TextStyle(
              color: AiMsgColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: AiMsgSpacing.sm),
          const Text(
            '确保其他设备也运行 AIMsg',
            style: TextStyle(
              color: AiMsgColors.textSecondary,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactCard(Contact c) {
    return Card(
      elevation: 0,
      color: AiMsgColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AiMsgRadius.card),
        side: BorderSide(color: Colors.black.withOpacity(0.05)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AiMsgSpacing.md),
        child: Row(
          children: [
            AvatarWidget(
              fingerprint: c.fingerprint,
              seed: c.avatarSeed,
              alias: c.displayName,
              size: 48,
              online: true,
            ),
            const SizedBox(width: AiMsgSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.displayName,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${c.ip}:${c.port}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AiMsgColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            OutlinedButton(
              onPressed: () async {
                final db = context.read(chatDbProvider);
                final existing = await db.getConversation(c.fingerprint);
                if (existing == null) {
                  await db.upsertConversation(
                    Conversation(
                      fingerprint: c.fingerprint,
                      avatarSeed: c.avatarSeed,
                    ),
                  );
                }
                if (mounted) Navigator.pop(context, c.fingerprint);
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: AiMsgColors.primary,
                side: const BorderSide(color: AiMsgColors.primary),
              ),
              child: const Text('聊天'),
            ),
          ],
        ),
      ),
    );
  }

  void _triggerBroadcast() {
    final multicast = context.read(chatMulticastProvider);
    multicast?.sendPresence();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已广播发现请求')),
    );
  }

  Future<void> _addManually() async {
    final ip = _ipController.text.trim();
    if (ip.isEmpty) return;
    final runtime = context.read(chatRuntimeProvider);
    if (runtime == null) {
      _showError('运行时尚未就绪');
      return;
    }
    final db = context.read(chatDbProvider);
    final fp = 'manual-$ip';
    final c = Contact(
      fingerprint: fp,
      alias: ip,
      ip: ip,
      port: runtime.port,
      avatarSeed: ip.hashCode,
      lastSeen: DateTime.now().millisecondsSinceEpoch,
    );
    await db.upsertContact(c);
    await db.upsertConversation(
      Conversation(fingerprint: fp, avatarSeed: c.avatarSeed),
    );
    _ipController.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已添加 $ip')),
      );
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }
}
