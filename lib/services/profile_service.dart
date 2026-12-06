import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/local_profile.dart';

/// Persists and broadcasts the user's local-only profile (name & avatar)
/// using SharedPreferences so every screen stays in sync without any server.
class ProfileService {
  static const String _storageKey = 'local_user_profile_v1';

  static final ValueNotifier<LocalProfile> notifier =
      ValueNotifier<LocalProfile>(LocalProfile.defaults);

  static LocalProfile get current => notifier.value;

  /// Loads the saved local profile from device storage.
  Future<LocalProfile> loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_storageKey);
    if (jsonStr == null || jsonStr.isEmpty) {
      notifier.value = LocalProfile.defaults;
      return notifier.value;
    }

    try {
      final decoded = json.decode(jsonStr) as Map<String, dynamic>;
      final profile = LocalProfile.fromJson(decoded);
      notifier.value = profile;
      return profile;
    } catch (e) {
      debugPrint('Ignoring unreadable local profile: $e');
      notifier.value = LocalProfile.defaults;
      return notifier.value;
    }
  }

  /// Saves the updated profile locally on this device.
  Future<LocalProfile> saveProfile(LocalProfile profile) async {
    final trimmedName = profile.name.trim();
    final sanitized = profile.copyWith(
      name: trimmedName.isEmpty ? LocalProfile.defaultName : trimmedName,
      avatarId: AvatarPreset.byId(profile.avatarId).id,
    );

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, json.encode(sanitized.toJson()));
    notifier.value = sanitized;
    return sanitized;
  }

  /// Resets the local profile back to defaults.
  Future<LocalProfile> resetProfile() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
    notifier.value = LocalProfile.defaults;
    return notifier.value;
  }
}
