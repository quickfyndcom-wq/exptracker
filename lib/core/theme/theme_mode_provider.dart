import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

final themeModeProvider = StateNotifierProvider<ThemeModeController, ThemeMode>(
  (ref) {
    return ThemeModeController();
  },
);

class ThemeModeController extends StateNotifier<ThemeMode> {
  ThemeModeController() : super(ThemeMode.light) {
    _load();
  }

  static const _key = 'fintrack_theme_mode';
  final _storage = const FlutterSecureStorage();

  Future<void> _load() async {
    // Soft lavender redesign is light-first; persist light so device dark mode
    // does not hide the new palette. Users can still switch later in Settings.
    state = ThemeMode.light;
    await _storage.write(key: _key, value: 'light');
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await _storage.write(key: _key, value: value);
  }
}
