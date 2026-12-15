import 'package:flutter/material.dart';

/// Mindaptix brand palette. Violet is the brand; status colours are semantic so that
/// approved / pending / rejected read at a glance.
class AppColors {
  AppColors._();

  // Brand
  static const Color primary = Color(0xFF6D28D9);
  static const Color primaryDark = Color(0xFF4C1D95);
  static const Color primaryLight = Color(0xFFF3EEFF);
  static const Color accent = Color(0xFF8B5CF6);

  // Dark brand surfaces (hero headers, drawer)
  static const Color brandDark = Color(0xFF14101F);
  static const Color brandDarkSecondary = Color(0xFF221A35);
  static const Color brandNavy = Color(0xFF2E2547);

  // Surfaces
  static const Color background = Color(0xFFF7F7FB);
  static const Color surface = Colors.white;
  static const Color surfaceMuted = Color(0xFFF2F1F7);
  static const Color border = Color(0xFFE6E4EF);
  static const Color borderLight = Color(0xFFF0EFF5);

  // Typography
  static const Color textPrimary = Color(0xFF16131F);
  static const Color textSecondary = Color(0xFF55516A);
  static const Color textMuted = Color(0xFF8C889E);

  // Status
  static const Color success = Color(0xFF15803D);
  static const Color successLight = Color(0xFFE8F7EE);
  static const Color warning = Color(0xFFB45309);
  static const Color warningLight = Color(0xFFFEF3E2);
  static const Color danger = Color(0xFFDC2626);
  static const Color dangerLight = Color(0xFFFDECEC);
  static const Color info = Color(0xFF2563EB);
  static const Color infoLight = Color(0xFFEAF1FE);

  static const Color purple = primary;
  static const Color purpleLight = primaryLight;
  static const Color cyan = Color(0xFF0891B2);
  static const Color cyanLight = Color(0xFFE6F6FA);

  static const LinearGradient heroGradient = LinearGradient(
    colors: [Color(0xFF2A1758), Color(0xFF6D28D9)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Colour pair for a status word coming from the CRM (APPROVED, PENDING, OVERDUE...).
  static (Color fg, Color bg) forStatus(String raw) {
    final value = raw.toUpperCase();
    bool has(List<String> words) => words.any(value.contains);
    if (has([
      'REJECT',
      'OVERDUE',
      'FAIL',
      'ABSENT',
      'LOST',
      'DAMAGED',
      'SUSPEND',
      'URGENT',
      'HIGH',
      'SUSPICIOUS',
      'ERROR',
      'MISSING',
    ])) {
      return (danger, dangerLight);
    }
    if (has([
      'PENDING',
      'REVIEW',
      'LATE',
      'HALF',
      'PLANNING',
      'MEDIUM',
      'PROGRESS',
      'RUNNING',
      'NOT MARKED',
      'DRAFT',
      'PARTIAL',
    ])) {
      return (warning, warningLight);
    }
    if (has([
      'APPROV',
      'PRESENT',
      'COMPLETE',
      'CLOSED',
      'PAID',
      'ACTIVE',
      'DONE',
      'SUBMITTED',
      'VERIFIED',
      'AVAILABLE',
      'RECEIVED',
      'CHECKED',
    ])) {
      return (success, successLight);
    }
    if (has([
      'ASSIGNED',
      'WFH',
      'FIELD',
      'OFFICE',
      'LOW',
      'INFO',
      'GENERAL',
      'EVENT',
    ])) {
      return (info, infoLight);
    }
    return (primary, primaryLight);
  }
}
