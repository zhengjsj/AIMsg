import 'package:flutter/material.dart';

/// AIMsg (QQ-style) color palette.
class AiMsgColors {
  const AiMsgColors._();

  static const Color primary = Color(0xFF12B7F5);
  static const Color primaryDark = Color(0xFF1A8FD6);
  static const Color accent = Color(0xFFFFC107);

  static const Color bubbleSelf = Color(0xFF95EC69);
  static const Color bubblePeer = Colors.white;

  static const Color background = Color(0xFFF5F6FA);
  static const Color card = Colors.white;

  static const Color online = Color(0xFF4CAF50);
  static const Color offline = Color(0xFF9E9E9E);

  static const Color unread = Color(0xFFFA5151);

  static const Color textPrimary = Color(0xFF1A1A1A);
  static const Color textSecondary = Color(0xFF8A8A8A);
}

class AiMsgSpacing {
  const AiMsgSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double sidebarWidth = 280;
}

class AiMsgRadius {
  const AiMsgRadius._();

  static const double card = 8;
  static const double bubble = 4;
  static const double button = 20;
}

extension AiMsgThemeData on ThemeData {
  ThemeData toAiMsgTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AiMsgColors.primary,
      brightness: brightness,
    );
    return copyWith(
      colorScheme: colorScheme,
      primaryColor: AiMsgColors.primary,
      scaffoldBackgroundColor: AiMsgColors.background,
      cardColor: AiMsgColors.card,
      appBarTheme: appBarTheme.copyWith(
        backgroundColor: AiMsgColors.card,
        foregroundColor: AiMsgColors.textPrimary,
        elevation: 0.5,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AiMsgColors.background,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AiMsgRadius.button),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AiMsgColors.primary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AiMsgRadius.button),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        ),
      ),
    );
  }
}
