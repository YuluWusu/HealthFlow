import 'package:flutter/material.dart';

import '../data/app_settings_store.dart';

/// Quản lý chế độ giao diện Sáng / Tối / Theo hệ thống, lưu vào SQLite `app_settings`.
class ThemeService extends ChangeNotifier {
  ThemeService._();

  static final ThemeService instance = ThemeService._();

  static const String _keyThemeMode = 'theme_mode';

  ThemeMode _mode = ThemeMode.light;

  ThemeMode get mode => _mode;

  String get label {
    switch (_mode) {
      case ThemeMode.light:
        return 'Sáng';
      case ThemeMode.dark:
        return 'Tối';
      case ThemeMode.system:
        return 'Theo hệ thống';
    }
  }

  Future<void> init() async {
    final saved = await AppSettingsStore.instance.getString(_keyThemeMode);
    _mode = switch (saved) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
  }

  Future<void> setMode(ThemeMode next) async {
    _mode = next;
    notifyListeners();
    final raw = switch (next) {
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
      ThemeMode.light => 'light',
    };
    await AppSettingsStore.instance.setString(_keyThemeMode, raw);
  }
}
