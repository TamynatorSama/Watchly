import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Generic local app settings persisted purely on-device.
class AppSettings {
  final bool autoPlayNext;
  final bool saveWatchHistory;
  final bool dataSaver;
  final bool showKeyboardHints;

  const AppSettings({
    this.autoPlayNext = true,
    this.saveWatchHistory = true,
    this.dataSaver = false,
    this.showKeyboardHints = true,
  });

  static const AppSettings defaults = AppSettings();

  AppSettings copyWith({
    bool? autoPlayNext,
    bool? saveWatchHistory,
    bool? dataSaver,
    bool? showKeyboardHints,
  }) {
    return AppSettings(
      autoPlayNext: autoPlayNext ?? this.autoPlayNext,
      saveWatchHistory: saveWatchHistory ?? this.saveWatchHistory,
      dataSaver: dataSaver ?? this.dataSaver,
      showKeyboardHints: showKeyboardHints ?? this.showKeyboardHints,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'auto_play_next': autoPlayNext,
      'save_watch_history': saveWatchHistory,
      'data_saver': dataSaver,
      'show_keyboard_hints': showKeyboardHints,
    };
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      autoPlayNext: (json['auto_play_next'] as bool?) ?? true,
      saveWatchHistory: (json['save_watch_history'] as bool?) ?? true,
      dataSaver: (json['data_saver'] as bool?) ?? false,
      showKeyboardHints: (json['show_keyboard_hints'] as bool?) ?? true,
    );
  }
}

class AppSettingsService {
  static const String _storageKey = 'local_app_settings_v1';

  static final ValueNotifier<AppSettings> notifier = ValueNotifier<AppSettings>(
    AppSettings.defaults,
  );

  static AppSettings get current => notifier.value;

  Future<AppSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_storageKey);
    if (jsonStr == null || jsonStr.isEmpty) {
      notifier.value = AppSettings.defaults;
      return notifier.value;
    }

    try {
      final decoded = json.decode(jsonStr) as Map<String, dynamic>;
      final settings = AppSettings.fromJson(decoded);
      notifier.value = settings;
      return settings;
    } catch (e) {
      debugPrint('Ignoring unreadable app settings: $e');
      notifier.value = AppSettings.defaults;
      return notifier.value;
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, json.encode(settings.toJson()));
    notifier.value = settings;
  }

  Future<void> resetSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
    notifier.value = AppSettings.defaults;
  }
}
