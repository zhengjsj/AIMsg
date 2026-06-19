import 'package:flutter/material.dart';

import '../theme/aimsg_theme.dart';

/// Placeholder shown when no conversation is selected.
class EmptyPaneWidget extends StatelessWidget {
  final VoidCallback? onOpenDiscovery;

  const EmptyPaneWidget({super.key, this.onOpenDiscovery});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AiMsgColors.background,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.forum_outlined,
              size: 80,
              color: AiMsgColors.primary,
            ),
            const SizedBox(height: AiMsgSpacing.lg),
            const Text(
              'AIMsg',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: AiMsgColors.primary,
              ),
            ),
            const SizedBox(height: AiMsgSpacing.sm),
            const Text(
              '局域网聊天',
              style: TextStyle(
                fontSize: 14,
                color: AiMsgColors.textSecondary,
              ),
            ),
            const SizedBox(height: AiMsgSpacing.xl),
            if (onOpenDiscovery != null)
              OutlinedButton.icon(
                onPressed: onOpenDiscovery,
                icon: const Icon(Icons.explore, size: 18),
                label: const Text('发现设备'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AiMsgColors.primary,
                  side: const BorderSide(color: AiMsgColors.primary),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AiMsgRadius.button),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
