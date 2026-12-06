import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/local_profile.dart';
import 'my_list_service.dart';
import 'profile_service.dart';
import 'watch_history_service.dart';

/// Immutable snapshot of Supabase auth & cloud sync state for reactive UI.
class AuthSnapshot {
  final bool isConfigured;
  final bool isSignedIn;
  final String? userId;
  final String? email;
  final String? displayName;
  final bool isSyncing;
  final DateTime? lastSyncedAt;
  final String? lastSyncError;

  const AuthSnapshot({
    this.isConfigured = false,
    this.isSignedIn = false,
    this.userId,
    this.email,
    this.displayName,
    this.isSyncing = false,
    this.lastSyncedAt,
    this.lastSyncError,
  });

  static const AuthSnapshot guest = AuthSnapshot();

  AuthSnapshot copyWith({
    bool? isConfigured,
    bool? isSignedIn,
    String? userId,
    String? email,
    String? displayName,
    bool? isSyncing,
    DateTime? lastSyncedAt,
    String? lastSyncError,
    bool clearUser = false,
    bool clearSyncError = false,
  }) {
    return AuthSnapshot(
      isConfigured: isConfigured ?? this.isConfigured,
      isSignedIn: clearUser ? false : (isSignedIn ?? this.isSignedIn),
      userId: clearUser ? null : (userId ?? this.userId),
      email: clearUser ? null : (email ?? this.email),
      displayName: clearUser ? null : (displayName ?? this.displayName),
      isSyncing: isSyncing ?? this.isSyncing,
      lastSyncedAt: clearUser ? null : (lastSyncedAt ?? this.lastSyncedAt),
      lastSyncError: clearSyncError
          ? null
          : (lastSyncError ?? this.lastSyncError),
    );
  }
}

/// Result returned from [SupabaseService.signIn] / [SupabaseService.signUp].
class AuthActionResult {
  final bool success;
  final bool requiresEmailConfirmation;
  final String? message;

  const AuthActionResult({
    required this.success,
    this.requiresEmailConfirmation = false,
    this.message,
  });
}

/// Centralizes Supabase initialization, optional authentication, and automatic
/// watch-history cloud sync while keeping guest mode 100% functional.
class SupabaseService {
  SupabaseService._();

  static bool _initialized = false;
  static StreamSubscription<AuthState>? _authSub;
  static Future<bool>? _inFlightSync;
  static bool _suppressNextAuthSync = false;

  static final ValueNotifier<AuthSnapshot> authNotifier =
      ValueNotifier<AuthSnapshot>(AuthSnapshot.guest);

  static AuthSnapshot get currentAuth => authNotifier.value;

  static bool get isInitialized => _initialized;

  static bool get isSignedIn => _initialized && currentUser != null;

  static SupabaseClient? get client =>
      _initialized ? Supabase.instance.client : null;

  static User? get currentUser => client?.auth.currentUser;

  /// Initializes Supabase if `SUPABASE_URL` and `SUPABASE_ANON_KEY` are
  /// configured in `.env`. Safely no-ops if keys are absent so guest mode
  /// always works out of the box.
  static Future<void> initialize() async {
    if (_initialized) return;

    String url = '';
    String key = '';
    try {
      url = (dotenv.env['SUPABASE_URL'] ?? '').trim();
      key =
          (dotenv.env['SUPABASE_PUBLISHABLE_KEY'] ??
                  dotenv.env['SUPABASE_ANON_KEY'] ??
                  '')
              .trim();
    } catch (_) {
      // dotenv not loaded (e.g. unit/widget tests).
    }

    final hasValidConfig =
        url.isNotEmpty &&
        key.isNotEmpty &&
        (url.startsWith('https://') || url.startsWith('http://')) &&
        !url.contains('your-project');

    if (!hasValidConfig) {
      authNotifier.value = const AuthSnapshot(isConfigured: false);
      return;
    }

    try {
      await Supabase.initialize(url: url, publishableKey: key);
      _initialized = true;
      _syncSnapshotFromUser(currentUser);
      _listenToAuthChanges();
    } catch (e) {
      debugPrint('Supabase initialization skipped: $e');
      _initialized = false;
      authNotifier.value = const AuthSnapshot(isConfigured: false);
    }
  }

  static void _listenToAuthChanges() {
    _authSub?.cancel();
    _authSub = client?.auth.onAuthStateChange.listen((data) {
      final event = data.event;
      final user = data.session?.user;
      _syncSnapshotFromUser(user);

      if ((event == AuthChangeEvent.signedIn ||
              event == AuthChangeEvent.initialSession) &&
          user != null) {
        if (_suppressNextAuthSync) {
          _suppressNextAuthSync = false;
          return;
        }
        unawaited(_onUserAuthenticated(user));
      }
    });
  }

  static void _syncSnapshotFromUser(User? user) {
    if (user == null) {
      authNotifier.value = authNotifier.value.copyWith(
        isConfigured: _initialized,
        clearUser: true,
        isSyncing: false,
        clearSyncError: true,
      );
      return;
    }

    final metadataName = (user.userMetadata?['display_name'] as String?)
        ?.trim();
    authNotifier.value = authNotifier.value.copyWith(
      isConfigured: _initialized,
      isSignedIn: true,
      userId: user.id,
      email: user.email,
      displayName: (metadataName != null && metadataName.isNotEmpty)
          ? metadataName
          : null,
    );
  }

  /// Syncs display name (if local is still default) and pushes/pulls watch
  /// history seamlessly whenever a user signs in or restores a session.
  static Future<bool> _onUserAuthenticated(User user) async {
    final metadataName = (user.userMetadata?['display_name'] as String?)
        ?.trim();
    if (metadataName != null && metadataName.isNotEmpty) {
      final profileService = ProfileService();
      final local = await profileService.loadProfile();
      if (local.name == LocalProfile.defaultName) {
        await profileService.saveProfile(local.copyWith(name: metadataName));
      }
    }

    return syncNow();
  }

  /// Best-effort sync of the user's display name to Supabase user metadata
  /// when signed in so their name stays consistent across mobile and PC.
  static Future<void> updateDisplayName(String displayName) async {
    if (!isSignedIn || client == null) return;
    final trimmed = displayName.trim();
    if (trimmed.isEmpty) return;

    try {
      final response = await client!.auth.updateUser(
        UserAttributes(data: {'display_name': trimmed}),
      );
      if (response.user != null) {
        _syncSnapshotFromUser(response.user);
      }
    } catch (e) {
      debugPrint('Failed to sync display name to Supabase: $e');
    }
  }

  /// Signs into an existing Supabase account and immediately merges local
  /// device watch history with the account's cloud watch history.
  static Future<AuthActionResult> signIn({
    required String email,
    required String password,
  }) async {
    if (!_initialized || client == null) {
      return const AuthActionResult(
        success: false,
        message:
            'Supabase is not connected yet. Add SUPABASE_URL and SUPABASE_ANON_KEY to your .env file to enable online accounts.',
      );
    }

    try {
      _suppressNextAuthSync = true;
      final response = await client!.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final user = response.user;
      _syncSnapshotFromUser(user);
      var synced = true;
      if (user != null) {
        synced = await _onUserAuthenticated(user);
      }
      return AuthActionResult(
        success: true,
        message: synced
            ? 'Signed in and watch history synced.'
            : 'Signed in. Cloud sync will retry automatically.',
      );
    } on AuthException catch (e) {
      _suppressNextAuthSync = false;
      return AuthActionResult(success: false, message: e.message);
    } catch (e) {
      _suppressNextAuthSync = false;
      return AuthActionResult(
        success: false,
        message: 'Unable to sign in right now: $e',
      );
    }
  }

  /// Creates a new Supabase account and syncs any existing local watch history
  /// to the new account once signed in.
  static Future<AuthActionResult> signUp({
    required String email,
    required String password,
    String? displayName,
  }) async {
    if (!_initialized || client == null) {
      return const AuthActionResult(
        success: false,
        message:
            'Supabase is not connected yet. Add SUPABASE_URL and SUPABASE_ANON_KEY to your .env file to enable online accounts.',
      );
    }

    final trimmedName = displayName?.trim() ?? '';
    try {
      _suppressNextAuthSync = true;
      final response = await client!.auth.signUp(
        email: email.trim(),
        password: password,
        data: trimmedName.isNotEmpty ? {'display_name': trimmedName} : null,
      );

      if (trimmedName.isNotEmpty) {
        final profileService = ProfileService();
        final current = await profileService.loadProfile();
        await profileService.saveProfile(current.copyWith(name: trimmedName));
      }

      if (response.session != null && response.user != null) {
        _syncSnapshotFromUser(response.user);
        final synced = await _onUserAuthenticated(response.user!);
        return AuthActionResult(
          success: true,
          message: synced
              ? 'Account created and local watch history synced!'
              : 'Account created. Cloud sync will retry automatically.',
        );
      }

      _suppressNextAuthSync = false;
      return const AuthActionResult(
        success: true,
        requiresEmailConfirmation: true,
        message:
            'Account created! Check your email to confirm your address, then sign in to sync your watch history.',
      );
    } on AuthException catch (e) {
      _suppressNextAuthSync = false;
      return AuthActionResult(success: false, message: e.message);
    } catch (e) {
      _suppressNextAuthSync = false;
      return AuthActionResult(
        success: false,
        message: 'Unable to create account right now: $e',
      );
    }
  }

  /// Signs out and returns cleanly to Guest Mode (preserving local history).
  static Future<void> signOut() async {
    if (!_initialized || client == null) return;
    try {
      await client!.auth.signOut();
    } catch (e) {
      debugPrint('Supabase signOut error: $e');
    }
    _syncSnapshotFromUser(null);
  }

  /// Runs a full bidirectional watch history sync with Supabase.
  /// Concurrent calls share the same in-flight future so callers always wait
  /// for the actual sync outcome.
  static Future<bool> syncNow() {
    if (!isSignedIn) return Future.value(false);
    final existing = _inFlightSync;
    if (existing != null) return existing;

    final future = _performSync();
    _inFlightSync = future;
    future.whenComplete(() {
      if (identical(_inFlightSync, future)) {
        _inFlightSync = null;
      }
    });
    return future;
  }

  /// Triggers a background sync only if signed in and the last successful sync
  /// was longer than [minInterval] ago (or had an error). Ideal for app resume
  /// and tab switches so rapid switching never spams Supabase.
  static Future<bool> syncIfStale({
    Duration minInterval = const Duration(seconds: 15),
  }) {
    if (!isSignedIn) return Future.value(false);
    final auth = authNotifier.value;
    if (auth.isSyncing) return _inFlightSync ?? Future.value(true);
    final last = auth.lastSyncedAt;
    if (last != null &&
        auth.lastSyncError == null &&
        DateTime.now().difference(last) < minInterval) {
      return Future.value(true);
    }
    return syncNow();
  }

  static Future<bool> _performSync() async {
    authNotifier.value = authNotifier.value.copyWith(
      isSyncing: true,
      clearSyncError: true,
    );

    try {
      await WatchHistoryService().syncWithCloud();
      await MyListService().syncWithCloud();
      authNotifier.value = authNotifier.value.copyWith(
        isSyncing: false,
        lastSyncedAt: DateTime.now(),
        clearSyncError: true,
      );
      return true;
    } on PostgrestException catch (e) {
      debugPrint('Watch history cloud sync failed: $e');
      final errorMessage = switch (e.code) {
        '42501' =>
          'Cloud sync permission denied. Re-run supabase_schema.sql in your Supabase SQL Editor.',
        '42P01' =>
          'Cloud sync table not found. Run supabase_schema.sql in your Supabase SQL Editor.',
        _ => 'Sync failed. Check your connection and try again.',
      };
      authNotifier.value = authNotifier.value.copyWith(
        isSyncing: false,
        lastSyncError: errorMessage,
      );
      return false;
    } catch (e) {
      debugPrint('Watch history cloud sync failed: $e');
      authNotifier.value = authNotifier.value.copyWith(
        isSyncing: false,
        lastSyncError: 'Sync failed. Check your connection and try again.',
      );
      return false;
    }
  }

  /// Updates [authNotifier] after an incremental background cloud write succeeds.
  static void markSynced() {
    if (!authNotifier.value.isSignedIn) return;
    authNotifier.value = authNotifier.value.copyWith(
      lastSyncedAt: DateTime.now(),
      clearSyncError: true,
    );
  }

  /// Updates [authNotifier] when an incremental background cloud write fails.
  static void markSyncError(String message) {
    if (!authNotifier.value.isSignedIn) return;
    authNotifier.value = authNotifier.value.copyWith(lastSyncError: message);
  }

  /// Test helper to reset notifier state between unit/widget tests.
  @visibleForTesting
  static void setTestAuthState(AuthSnapshot snapshot) {
    authNotifier.value = snapshot;
  }
}
