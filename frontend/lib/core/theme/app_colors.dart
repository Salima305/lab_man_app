import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Brand (dark theme uses the bright teal; light theme uses a deeper teal
  // so white button text and teal links stay readable on light surfaces).
  static const Color primary = Color(0xFF14B8A6);
  static const Color primaryDark = Color(0xFF0F766E);

  // Light theme brand colours (same family as the login page).
  static const Color lightPrimary = Color(0xFF176E7B);
  static const Color lightPrimaryContainer = Color(0xFFDDEFEF);
  static const Color lightOnPrimaryContainer = Color(0xFF15575E);
  static const Color lightSecondary = Color(0xFF2F918A);

  // Dark theme
  static const Color darkBackground = Color(0xFF1D1F23);
  static const Color darkSurface = Color(0xFF25272C);
  static const Color darkElevatedSurface = Color(0xFF2D3036);
  static const Color darkBorder = Color(0xFF3B3E45);

  static const Color darkText = Color(0xFFF1F2F3);
  static const Color darkMutedText = Color(0xFFA6ABB1);

  // Light theme - default
  static const Color lightBackground = Color(0xFFF4F7F7);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightElevatedSurface = Color(0xFFF7FAFA);
  static const Color lightBorder = Color(0xFFDCE5E6);

  static const Color lightText = Color(0xFF172033);
  static const Color lightMutedText = Color(0xFF5B6B73);

  // Clinical result status (bright shades, used on dark backgrounds)
  static const Color normal = Color(0xFF22C55E);
  static const Color pending = Color(0xFFF59E0B);
  static const Color high = Color(0xFFEF4444);
  static const Color low = Color(0xFF60A5FA);

  // Deeper shades of the same status colours for light backgrounds.
  static const Color normalOnLight = Color(0xFF15803D);
  static const Color pendingOnLight = Color(0xFFB45309);
  static const Color highOnLight = Color(0xFFB91C1C);
  static const Color lowOnLight = Color(0xFF1D4ED8);

  /// Returns a status colour that is readable in the current theme.
  ///
  /// Pass one of [normal], [pending], [high] or [low]; in light mode the
  /// deeper shade is returned.
  static Color status(BuildContext context, Color statusColor) {
    if (Theme.of(context).brightness == Brightness.dark) return statusColor;

    if (statusColor == normal) return normalOnLight;
    if (statusColor == pending) return pendingOnLight;
    if (statusColor == high) return highOnLight;
    if (statusColor == low) return lowOnLight;
    return statusColor;
  }
}
