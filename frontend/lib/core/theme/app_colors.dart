import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Brand
  static const Color primary = Color(0xFF14B8A6);
  static const Color primaryDark = Color(0xFF0F766E);

  // Dark theme - default
  static const Color darkBackground = Color(0xFF1D1F23);
  static const Color darkSurface = Color(0xFF25272C);
  static const Color darkElevatedSurface = Color(0xFF2D3036);
  static const Color darkBorder = Color(0xFF3B3E45);

  static const Color darkText = Color(0xFFF1F2F3);
  static const Color darkMutedText = Color(0xFFA6ABB1);

  // Light theme
  static const Color lightBackground = Color(0xFFF4F7FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightElevatedSurface = Color(0xFFEFF4F8);
  static const Color lightBorder = Color(0xFFDCE4EC);

  static const Color lightText = Color(0xFF172033);
  static const Color lightMutedText = Color(0xFF64748B);

  // Clinical result status
  static const Color normal = Color(0xFF22C55E);
  static const Color pending = Color(0xFFF59E0B);
  static const Color high = Color(0xFFEF4444);
  static const Color low = Color(0xFF60A5FA);
}
