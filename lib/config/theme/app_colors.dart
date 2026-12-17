import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Core Architectural Slate & Minimalist Palette
  static const Color primary = Color(0xFF0F172A);
  static const Color primaryLight = Color(0xFF334155);
  static const Color primaryDark = Color(0xFF020617);
  static const Color brandAccent = Color(0xFF1864E8);
  static const Color accent = Color(0xFF1864E8);
  static const Color accentLight = Color(0xFFEFF6FF);

  static const Color background = Color(0xFFF8FAFC);
  static const Color backgroundSoft = Color(0xFFF1F5F9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceLight = Color(0xFFF8FAFC);
  static const Color surfaceElevated = Color(0xFFF1F5F9);
  static const Color cardBg = Color(0xFFFFFFFF);

  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF64748B);

  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);
  static const Color info = Color(0xFF1864E8);

  static const Color border = Color(0xFFE2E8F0);
  static const Color borderSubtle = Color(0xFFF1F5F9);

  static const LinearGradient brandGradient = LinearGradient(
    colors: [primary, primary],
  );

  static const LinearGradient goldGradient = LinearGradient(
    colors: [primary, primary],
  );

  /// Primary blue solid used for hero surfaces and primary actions.
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [primary, primary],
  );

  /// Cool solid used for informational surfaces.
  static const LinearGradient oceanGradient = LinearGradient(
    colors: [primary, primary],
  );

  /// Solid accent used for offers, promos and highlights.
  static const LinearGradient sunsetGradient = LinearGradient(
    colors: [primary, primary],
  );

  /// Fresh solid used for success / booking confirmations.
  static const LinearGradient successGradient = LinearGradient(
    colors: [success, success],
  );
}

/// Soft, layered elevation shadows used across cards and sheets.
///
/// Keeping them in one place avoids the "flat grey border" look and gives
/// every surface the same depth language.
class AppShadows {
  AppShadows._();

  static const List<BoxShadow> xs = [
    BoxShadow(
      color: Color(0x0D0F172A),
      blurRadius: 6,
      offset: Offset(0, 2),
    ),
  ];

  static const List<BoxShadow> sm = [
    BoxShadow(
      color: Color(0x0F0F172A),
      blurRadius: 14,
      offset: Offset(0, 4),
    ),
  ];

  static const List<BoxShadow> md = [
    BoxShadow(
      color: Color(0x140F172A),
      blurRadius: 24,
      offset: Offset(0, 10),
    ),
  ];

  static const List<BoxShadow> lg = [
    BoxShadow(
      color: Color(0x1A0F172A),
      blurRadius: 36,
      offset: Offset(0, 16),
    ),
  ];

  /// Coloured glow used behind primary brand surfaces.
  static List<BoxShadow> glow(Color color) => [
        BoxShadow(
          color: color.withValues(alpha: 0.28),
          blurRadius: 22,
          offset: const Offset(0, 8),
        ),
      ];

  /// Neutral glow used when a card lifts on press.
  static const List<BoxShadow> lift = [
    BoxShadow(
      color: Color(0x1F0F172A),
      blurRadius: 26,
      offset: Offset(0, 12),
    ),
  ];
}
