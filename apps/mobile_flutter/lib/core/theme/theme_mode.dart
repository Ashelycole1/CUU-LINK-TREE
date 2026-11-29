import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Light, dark, or whatever the phone is set to.
///
/// Starts on [ThemeMode.system] and switches to the remembered choice
/// as soon as it has been read, which is before the first frame on any
/// real phone.
class ThemeModeController extends Notifier<ThemeMode> {
  static const String _key = 'theme_mode_v1';

  @override
  ThemeMode build() {
    unawaited(Future.microtask(_load));
    return ThemeMode.system;
  }

  /// Uses [mode] from now on, and remembers it.
  Future<void> choose(ThemeMode mode) async {
    state = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, mode.name);
    } on Exception {
      // Not remembered this time; the choice still applies until restart.
    }
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(_key);
      for (final mode in ThemeMode.values) {
        if (mode.name == stored) state = mode;
      }
    } on Exception {
      // Keep following the phone.
    }
  }
}

/// The app's light/dark choice.
final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);
