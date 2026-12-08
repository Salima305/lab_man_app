import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeModeController extends Notifier<ThemeMode> {
  // New key, so everyone starts on the new default (Light). A choice made
  // with the theme switch after this is saved and remembered as before.
  static const String _themePreferenceKey = 'labflow_theme_mode_v2';

  bool _userChangedTheme = false;

  @override
  ThemeMode build() {
    _loadSavedTheme();
    return ThemeMode.light;
  }

  Future<void> _loadSavedTheme() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final savedTheme = preferences.getString(_themePreferenceKey);

      // Do not overwrite a theme the user changed while loading.
      if (_userChangedTheme) return;

      if (savedTheme == 'dark') {
        state = ThemeMode.dark;
      } else {
        state = ThemeMode.light;
      }
    } catch (_) {
      // If preferences cannot be read, keep Light Mode as default.
    }
  }

  void toggleTheme() {
    _userChangedTheme = true;

    state = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;

    unawaited(_saveTheme(state));
  }

  void setThemeMode(ThemeMode mode) {
    _userChangedTheme = true;
    state = mode;

    unawaited(_saveTheme(mode));
  }

  Future<void> _saveTheme(ThemeMode mode) async {
    try {
      final preferences = await SharedPreferences.getInstance();

      await preferences.setString(
        _themePreferenceKey,
        mode == ThemeMode.light ? 'light' : 'dark',
      );
    } catch (_) {
      // Theme still changes for the current session.
    }
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);
