import 'package:flutter/material.dart';

class AppColors {
  // Brand palette (from user color scheme)
  // #486E8A - Deep Slate Blue
  // #7E98A8 - Muted Steel Blue
  // #6D7064 - Dark Sage Olive
  // #9CA38E - Soft Moss Green
  // #C0C4B7 - Light Sage Tint

  // Primary brand palette (Slate Blue)
  static const Color primary = Color(0xFF486E8A);
  static const Color primaryLight = Color(0xFF7E98A8);
  static const Color primaryDark = Color(0xFF33536C);
  static const Color primaryContainer = Color(0xFFD6E2EA);

  // Secondary brand palette (Sage / Olive)
  static const Color secondary = Color(0xFF6D7064);
  static const Color secondaryLight = Color(0xFF9CA38E);
  static const Color secondaryDark = Color(0xFF53564C);
  static const Color secondaryContainer = Color(0xFFE2E6DF);

  // Accent & Light Sage Tint
  static const Color sageAccent = Color(0xFFC0C4B7);

  // Neutrals / Surfaces
  static const Color background = Color(0xFFF7F8F7);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceVariant = Color(0xFFECEFEA);
  static const Color textPrimary = Color(0xFF1E2830);
  static const Color textSecondary = Color(0xFF556066);
  static const Color textTertiary = Color(0xFF88959D);
  static const Color border = Color(0xFFD0D5CD);
  static const Color divider = Color(0xFFC0C4B7);

  // Status colors (harmonized with palette)
  static const Color pending = Color(0xFFD97706); // Warm Amber
  static const Color pendingLight = Color(0xFFFEF3C7);
  static const Color approved = Color(0xFF2E7D52); // Forest Sage Green
  static const Color approvedLight = Color(0xFFE1EFE6);
  static const Color rejected = Color(0xFFC53030); // Deep Brick Red
  static const Color rejectedLight = Color(0xFFFDE8E8);
  static const Color cancelled = Color(0xFF6D7064);
  static const Color cancelledLight = Color(0xFFECEFEA);

  // Offline / Sync indicator colors
  static const Color offline = Color(0xFFD97706);
  static const Color offlineLight = Color(0xFFFEF3C7);
  static const Color synced = Color(0xFF2E7D52);
  static const Color syncedLight = Color(0xFFE1EFE6);
}
