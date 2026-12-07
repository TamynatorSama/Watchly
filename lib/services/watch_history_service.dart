import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/watch_history_item.dart';
import '../models/media_item.dart';
import 'app_settings_service.dart';
import 'supabase_service.dart';

/// Result of merging local device watch history with Supabase cloud history.
class WatchHistoryMergeResult {
  final List<WatchHistoryItem> merged;
  final List<WatchHistoryItem> toUpload;

  const WatchHistoryMergeResult({required this.merged, required this.toUpload});
}

class WatchHistoryService {
  static const String _storageKey = 'watch_history';
  static const String _supabaseTable = 'watch_history';
  static const int _maxHistoryItems = 50;

  /// Seconds another episode must play before it replaces the saved one.
  static const int takeOverSeconds = 30;

  /// Incremented whenever watch history is modified locally or synced from
  /// Supabase so Home, Profile, and Settings stay automatically up to date.
  static final ValueNotifier<int> revisionNotifier = ValueNotifier<int>(0);

  static void _notifyChanged() {
    revisionNotifier.value = revisionNotifier.value + 1;
  }

  /// Pure bidirectional merge between local device history and remote cloud
  /// history.
  ///
  /// - Items only on this device are kept AND marked for upload so logging into
  ///   an existing account pushes local device history up to Supabase.
  /// - Items only in Supabase are pulled into the merged list.
  /// - Items present in both keep whichever has the newer [lastWatched] time
  ///   (and upload to Supabase if the local copy is newer).
  static WatchHistoryMergeResult mergeHistories({
    required List<WatchHistoryItem> local,
    required List<WatchHistoryItem> remote,
    int maxItems = _maxHistoryItems,
  }) {
    final Map<String, WatchHistoryItem> remoteByKey = {
      for (final item in remote) item.uniqueKey: item,
    };
    final Map<String, WatchHistoryItem> mergedByKey = {
      for (final item in remote) item.uniqueKey: item,
    };
    final List<WatchHistoryItem> toUpload = [];

    for (final localItem in local) {
      final remoteItem = remoteByKey[localItem.uniqueKey];
      if (remoteItem == null) {
        // Watched locally (e.g. as guest or offline): push to Supabase.
        mergedByKey[localItem.uniqueKey] = localItem;
        toUpload.add(localItem);
      } else if (localItem.lastWatched.isAfter(remoteItem.lastWatched)) {
        // Local progress is newer: keep local and update Supabase.
        mergedByKey[localItem.uniqueKey] = localItem;
        toUpload.add(localItem);
      } else {
        // Remote copy is equal or newer: keep remote.
        mergedByKey[localItem.uniqueKey] = remoteItem;
      }
    }

    final merged = mergedByKey.values.toList()
      ..sort((a, b) => b.lastWatched.compareTo(a.lastWatched));

    final trimmed = merged.take(maxItems).toList();
    final trimmedKeys = {for (final item in trimmed) item.uniqueKey};
    final filteredUploads = toUpload
        .where((item) => trimmedKeys.contains(item.uniqueKey))
        .toList();

    return WatchHistoryMergeResult(merged: trimmed, toUpload: filteredUploads);
  }

  /// Get all watch history items, sorted by most recently watched first.
  Future<List<WatchHistoryItem>> getWatchHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final String? jsonStr = prefs.getString(_storageKey);
    if (jsonStr == null || jsonStr.isEmpty) return [];

    try {
      final items = WatchHistoryItem.decodeList(jsonStr);
      items.sort((a, b) => b.lastWatched.compareTo(a.lastWatched));
      return items;
    } catch (e) {
      // Bad saved data shouldn't crash the home screen on every launch.
      debugPrint('Ignoring unreadable watch history: $e');
      return [];
    }
  }

  /// Add or update a watch history entry locally, and push it to Supabase
  /// when the user is signed in and [syncToCloud] is true.
  ///
  /// Without [positionSeconds], a saved position for the same episode (or
  /// movie) is kept, so opening the player doesn't wipe where you stopped.
  ///
  /// A show's row only moves to another episode once that episode has played
  /// [takeOverSeconds] (or [takeOver] is set, when playback can't be
  /// tracked); skipping ahead and straight back leaves the row alone. When
  /// it does move, the old episode's position is kept as the previous one.
  ///
  /// [server] is the [StreamServer.name] that played it; null keeps the
  /// saved one.
  Future<void> addToHistory(
    MediaItem item, {
    int season = 1,
    int episode = 1,
    int? positionSeconds,
    int? durationSeconds,
    String? server,
    bool takeOver = false,
    bool syncToCloud = true,
  }) async {
    final settings = await AppSettingsService().loadSettings();
    if (!settings.saveWatchHistory) return;

    final prefs = await SharedPreferences.getInstance();
    final history = await getWatchHistory();

    WatchHistoryItem? previous;
    for (final h in history) {
      if (h.tmdbId == item.id && h.isMovie == item.isMovie) {
        previous = h;
        break;
      }
    }
    final sameVideo =
        previous != null &&
        (item.isMovie ||
            (previous.season == season && previous.episode == episode));
    final otherEpisode = previous != null && !sameVideo;
    if (otherEpisode && !takeOver && (positionSeconds ?? 0) < takeOverSeconds) {
      return;
    }

    history.removeWhere(
      (h) => h.tmdbId == item.id && h.isMovie == item.isMovie,
    );

    final newEntry = WatchHistoryItem.fromMediaItem(
      item,
      season: season,
      episode: episode,
      positionSeconds:
          positionSeconds ?? (sameVideo ? previous.positionSeconds : 0),
      durationSeconds:
          durationSeconds ?? (sameVideo ? previous.durationSeconds : 0),
      server: server ?? previous?.server,
      prevSeason: otherEpisode ? previous.season : previous?.prevSeason,
      prevEpisode: otherEpisode ? previous.episode : previous?.prevEpisode,
      prevPositionSeconds: otherEpisode
          ? previous.positionSeconds
          : previous?.prevPositionSeconds ?? 0,
      prevDurationSeconds: otherEpisode
          ? previous.durationSeconds
          : previous?.prevDurationSeconds ?? 0,
    );
    history.insert(0, newEntry);

    final trimmed = history.take(_maxHistoryItems).toList();
    await prefs.setString(_storageKey, WatchHistoryItem.encodeList(trimmed));
    _notifyChanged();

    if (syncToCloud && SupabaseService.isSignedIn) {
      unawaited(_upsertSingleToCloud(newEntry));
    }
  }

  /// The history entry for one title, after pulling its row from Supabase so
  /// a position saved on another device since startup is picked up. Falls
  /// back to the local entry when offline, signed out, or slow.
  Future<WatchHistoryItem?> refreshEntryFromCloud(
    int tmdbId, {
    required bool isMovie,
  }) async {
    final local = await getHistoryEntry(tmdbId, isMovie: isMovie);
    final client = SupabaseService.client;
    final user = SupabaseService.currentUser;
    if (client == null || user == null) return local;

    try {
      final row = await client
          .from(_supabaseTable)
          .select()
          .eq('user_id', user.id)
          .eq('tmdb_id', tmdbId)
          .eq('is_movie', isMovie)
          .maybeSingle()
          .timeout(const Duration(seconds: 4));
      if (row == null) return local;

      final remote = WatchHistoryItem.fromSupabaseRow(
        Map<String, dynamic>.from(row),
      );
      if (local != null && !remote.lastWatched.isAfter(local.lastWatched)) {
        return local;
      }

      final prefs = await SharedPreferences.getInstance();
      final history = await getWatchHistory()
        ..removeWhere((h) => h.tmdbId == tmdbId && h.isMovie == isMovie)
        ..insert(0, remote);
      history.sort((a, b) => b.lastWatched.compareTo(a.lastWatched));
      await prefs.setString(
        _storageKey,
        WatchHistoryItem.encodeList(history.take(_maxHistoryItems).toList()),
      );
      _notifyChanged();
      return remote;
    } catch (e) {
      debugPrint('Could not refresh watch position from Supabase: $e');
      return local;
    }
  }

  /// Columns added after the table was first created. An older table may
  /// lack them, so sync drops whichever ones Supabase rejects.
  static const _optionalColumns = [
    'position_seconds',
    'duration_seconds',
    'server',
    'prev_season',
    'prev_episode',
    'prev_position_seconds',
    'prev_duration_seconds',
  ];
  static final Set<String> _missingCloudColumns = {};

  static Map<String, dynamic> _cloudRow(WatchHistoryItem item, String userId) {
    return item.toSupabaseRow(userId)
      ..removeWhere((key, _) => _missingCloudColumns.contains(key));
  }

  /// Upserts rows, retrying without any optional column the table doesn't
  /// have yet.
  Future<void> _upsertRows(
    SupabaseClient client,
    List<WatchHistoryItem> items,
    String userId,
  ) async {
    while (true) {
      try {
        await client
            .from(_supabaseTable)
            .upsert(
              items.map((item) => _cloudRow(item, userId)).toList(),
              onConflict: 'user_id,tmdb_id,is_movie',
            );
        return;
      } on PostgrestException catch (e) {
        // PostgREST quotes the column: "Could not find the 'server' column".
        final missing = {
          for (final c in _optionalColumns)
            if (e.message.contains("'$c'") || e.message.contains('"$c"')) c,
        }..removeAll(_missingCloudColumns);
        if (missing.isEmpty) rethrow;
        debugPrint(
          'watch_history lacks $missing; syncing without them. '
          'Run the ALTER TABLEs in supabase_schema.sql to add them.',
        );
        _missingCloudColumns.addAll(missing);
      }
    }
  }

  /// Remove a specific item from local history and from Supabase if signed in.
  Future<void> removeFromHistory(int tmdbId, {required bool isMovie}) async {
    final prefs = await SharedPreferences.getInstance();
    final history = await getWatchHistory();

    history.removeWhere((h) => h.tmdbId == tmdbId && h.isMovie == isMovie);
    await prefs.setString(_storageKey, WatchHistoryItem.encodeList(history));
    _notifyChanged();

    if (SupabaseService.isSignedIn) {
      unawaited(_deleteSingleFromCloud(tmdbId: tmdbId, isMovie: isMovie));
    }
  }

  /// Clear all watch history locally and on Supabase if signed in.
  Future<void> clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
    _notifyChanged();

    if (SupabaseService.isSignedIn) {
      unawaited(_clearCloudHistory());
    }
  }

  /// Full bidirectional sync between this device and Supabase.
  ///
  /// Automatically called on login, sign up, and app startup when signed in.
  Future<List<WatchHistoryItem>> syncWithCloud() async {
    final client = SupabaseService.client;
    final user = SupabaseService.currentUser;
    final local = await getWatchHistory();

    if (client == null || user == null) {
      return local;
    }

    final rawRows = await client
        .from(_supabaseTable)
        .select()
        .eq('user_id', user.id)
        .order('last_watched', ascending: false)
        .limit(_maxHistoryItems);

    final remote = <WatchHistoryItem>[];
    for (final row in (rawRows as List<dynamic>)) {
      try {
        remote.add(
          WatchHistoryItem.fromSupabaseRow(Map<String, dynamic>.from(row)),
        );
      } catch (e) {
        debugPrint('Skipping malformed remote watch history row: $e');
      }
    }

    final result = mergeHistories(local: local, remote: remote);

    if (result.toUpload.isNotEmpty) {
      await _upsertRows(client, result.toUpload, user.id);
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      WatchHistoryItem.encodeList(result.merged),
    );
    _notifyChanged();
    return result.merged;
  }

  Future<void> _upsertSingleToCloud(WatchHistoryItem entry) async {
    final client = SupabaseService.client;
    final user = SupabaseService.currentUser;
    if (client == null || user == null) return;

    try {
      await _upsertRows(client, [entry], user.id);
      SupabaseService.markSynced();
    } catch (e) {
      debugPrint('Failed to sync watch history item to Supabase: $e');
      SupabaseService.markSyncError(
        'Saved locally. Will sync to cloud when connection returns.',
      );
    }
  }

  Future<void> _deleteSingleFromCloud({
    required int tmdbId,
    required bool isMovie,
  }) async {
    final client = SupabaseService.client;
    final user = SupabaseService.currentUser;
    if (client == null || user == null) return;

    try {
      await client
          .from(_supabaseTable)
          .delete()
          .eq('user_id', user.id)
          .eq('tmdb_id', tmdbId)
          .eq('is_movie', isMovie);
      SupabaseService.markSynced();
    } catch (e) {
      debugPrint('Failed to delete watch history item from Supabase: $e');
      SupabaseService.markSyncError(
        'Removed locally. Cloud sync will retry automatically.',
      );
    }
  }

  Future<void> _clearCloudHistory() async {
    final client = SupabaseService.client;
    final user = SupabaseService.currentUser;
    if (client == null || user == null) return;

    try {
      await client.from(_supabaseTable).delete().eq('user_id', user.id);
      SupabaseService.markSynced();
    } catch (e) {
      debugPrint('Failed to clear cloud watch history on Supabase: $e');
      SupabaseService.markSyncError(
        'Cleared locally. Cloud sync will retry automatically.',
      );
    }
  }

  /// Get a specific history entry (useful for checking last watched episode).
  Future<WatchHistoryItem?> getHistoryEntry(
    int tmdbId, {
    required bool isMovie,
  }) async {
    final history = await getWatchHistory();
    try {
      return history.firstWhere(
        (h) => h.tmdbId == tmdbId && h.isMovie == isMovie,
      );
    } catch (_) {
      return null;
    }
  }
}
