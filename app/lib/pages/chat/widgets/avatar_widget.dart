import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/aimsg_theme.dart';

/// Renders an avatar circle generated from a seed.
///
/// Colors are derived deterministically so the same fingerprint always
/// shows the same gradient.
/// If a custom avatar path is provided, it will be used instead.
class AvatarWidget extends StatelessWidget {
  final String fingerprint;
  final int seed;
  final String? alias;
  final double size;
  final bool online;
  final String? customAvatarPath;

  const AvatarWidget({
    super.key,
    required this.fingerprint,
    required this.seed,
    this.alias,
    this.size = 40,
    this.online = false,
    this.customAvatarPath,
  });

  @override
  Widget build(BuildContext context) {
    final initial = _initial(alias ?? fingerprint);

    if (customAvatarPath != null && customAvatarPath!.isNotEmpty) {
      final file = File(customAvatarPath!);
      if (file.existsSync()) {
        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            children: [
              ClipOval(
                child: Image.file(
                  file,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                ),
              ),
              if (online)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: size * 0.3,
                    height: size * 0.3,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AiMsgColors.online,
                      border: Border.all(
                        color: Colors.white,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      }
    }

    final gradient = _gradientFor(seed);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: gradient,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: TextStyle(
                color: Colors.white,
                fontSize: size * 0.4,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (online)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: size * 0.3,
                height: size * 0.3,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AiMsgColors.online,
                  border: Border.all(
                    color: Colors.white,
                    width: 1.5,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Gradient _gradientFor(int seedValue) {
    final palette = _avatarPalette(seedValue.abs() % _palettes.length);
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: palette,
    );
  }

  String _initial(String input) {
    if (input.isEmpty) return '?';
    final trimmed = input.trim();
    return trimmed.characters.first.toUpperCase();
  }
}

const List<List<Color>> _palettes = [
  [Color(0xFF12B7F5), Color(0xFF1A8FD6)],
  [Color(0xFFE91E63), Color(0xFFAD1457)],
  [Color(0xFF9C27B0), Color(0xFF6A1B9A)],
  [Color(0xFF3F51B5), Color(0xFF283593)],
  [Color(0xFF009688), Color(0xFF00695C)],
  [Color(0xFFFF9800), Color(0xFFEF6C00)],
  [Color(0xFF4CAF50), Color(0xFF2E7D32)],
  [Color(0xFF795548), Color(0xFF4E342E)],
];

List<Color> _avatarPalette(int index) => _palettes[index];
