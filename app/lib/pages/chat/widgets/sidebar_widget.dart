import 'package:flutter/material.dart';

import '../../../model/chat/contact.dart';
import '../../../model/chat/conversation.dart';
import '../theme/aimsg_theme.dart';
import 'avatar_widget.dart';
import 'conversation_tile.dart';

class SidebarWidget extends StatefulWidget {
  final String selfAlias;
  final String selfFingerprint;
  final int selfAvatarSeed;
  final String? customAvatarPath;
  final List<Conversation> conversations;
  final Map<String, Contact> contactByFp;
  final String? selectedFingerprint;
  final ValueChanged<String> onConversationTap;
  final VoidCallback onOpenDiscovery;
  final VoidCallback onOpenSettings;
  final TextEditingController searchController;

  const SidebarWidget({
    super.key,
    required this.selfAlias,
    required this.selfFingerprint,
    required this.selfAvatarSeed,
    this.customAvatarPath,
    required this.conversations,
    required this.contactByFp,
    required this.selectedFingerprint,
    required this.onConversationTap,
    required this.onOpenDiscovery,
    required this.onOpenSettings,
    required this.searchController,
  });

  @override
  State<SidebarWidget> createState() => _SidebarWidgetState();
}

class _SidebarWidgetState extends State<SidebarWidget> {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: AiMsgSpacing.sidebarWidth,
      color: AiMsgColors.card,
      child: Column(
        children: [
          _buildSelfCard(),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AiMsgSpacing.md,
              vertical: AiMsgSpacing.sm,
            ),
            child: TextField(
              controller: widget.searchController,
              decoration: const InputDecoration(
                hintText: '搜索联系人',
                prefixIcon: Icon(Icons.search, size: 18),
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
              style: const TextStyle(fontSize: 13),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: widget.conversations.length,
              itemBuilder: (context, index) {
                final conv = widget.conversations[index];
                final contact = widget.contactByFp[conv.fingerprint];
                return ConversationTile(
                  conversation: conv,
                  displayName: contact?.displayName,
                  alias: contact?.alias,
                  isSelected: conv.fingerprint == widget.selectedFingerprint,
                  onTap: () => widget.onConversationTap(conv.fingerprint),
                );
              },
            ),
          ),
          const Divider(height: 1),
          _buildBottomBar(),
        ],
      ),
    );
  }

  Widget _buildSelfCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AiMsgSpacing.md,
        AiMsgSpacing.lg,
        AiMsgSpacing.md,
        AiMsgSpacing.md,
      ),
      child: Row(
        children: [
          AvatarWidget(
            fingerprint: widget.selfFingerprint,
            seed: widget.selfAvatarSeed,
            alias: widget.selfAlias,
            size: 40,
            customAvatarPath: widget.customAvatarPath,
          ),
          const SizedBox(width: AiMsgSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.selfAlias,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const Text(
                  '在线',
                  style: TextStyle(
                    fontSize: 11,
                    color: AiMsgColors.online,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh, size: 20),
            onPressed: widget.onOpenDiscovery,
            tooltip: '发现设备',
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AiMsgSpacing.sm,
        vertical: AiMsgSpacing.xs,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _navItem(
            icon: Icons.explore,
            label: '设备',
            onTap: widget.onOpenDiscovery,
          ),
          _navItem(
            icon: Icons.chat_bubble_outline,
            label: '消息',
            onTap: () {},
          ),
          _navItem(
            icon: Icons.settings_outlined,
            label: '设置',
            onTap: widget.onOpenSettings,
          ),
        ],
      ),
    );
  }

  Widget _navItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AiMsgRadius.card),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: AiMsgColors.textSecondary),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: AiMsgColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
