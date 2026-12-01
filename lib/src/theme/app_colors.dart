import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Brand Primaries
  static const Color primary = Color(0xFF6D28D9);
  static const Color primaryDark = Color(0xFF4C1D95);
  static const Color primaryLight = Color(0xFFF5F3FF);

  // Dark Brand Accents (Website Sidebar & Hero Gradient)
  static const Color brandDark = Color(0xFF111111);
  static const Color brandDarkSecondary = Color(0xFF1F1F1F);
  static const Color brandNavy = Color(0xFF2A2A2A);

  // Surfaces & Backgrounds
  static const Color background = Color(0xFFFAFAFA);
  static const Color surface = Colors.white;
  static const Color border = Color(0xFFE7E5E4);
  static const Color borderLight = Color(0xFFF5F5F4);

  // Typography
  static const Color textPrimary = Color(0xFF111111);
  static const Color textSecondary = Color(0xFF525252);
  static const Color textMuted = Color(0xFF8A8A8A);

  // Status Colors
  static const Color success = primary;
  static const Color successLight = primaryLight;

  static const Color warning = primary;
  static const Color warningLight = primaryLight;

  static const Color danger = primaryDark;
  static const Color dangerLight = primaryLight;

  static const Color purple = primary;
  static const Color purpleLight = Color(0xFFF5F3FF);

  static const Color cyan = primary;
  static const Color cyanLight = primaryLight;
}
