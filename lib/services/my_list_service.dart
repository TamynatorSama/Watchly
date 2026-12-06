import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/media_item.dart';
import 'supabase_service.dart';

/// Result of merging the local My List with the cloud copy.
class MyListMergeResult {
  /// Final list, newest first.
  final List<Map<String, dynamic>> merged;

  /// Local entries the cloud does not have yet.
  final List<Map<String, dynamic>> toUpload;

  const MyListMergeResult({required this.merged, required this.toUpload});
}

class MyListService {
  static const String _storageKey = 'my_list';
  static const String _supabaseTable = 'my_list';
  static const String _onConflict = 'user_id,tmdb_id,is_movie';

  /// `<userId>|<iso time>` of the last full sync on this device.
  static const String _lastSyncKey = 'my_list_last_sync';

  /// Keys (`<tmdbId>_<isMovie>`) removed locally whose cloud delete failed.
  static const String _pendingDeletesKey = 'my_list_pending_deletes';

  /// Incremented whenever My List is modified so screens stay in sync.
  static final ValueNotifier<int> revisionNotifier = ValueNotifier<int>(0);

  static void _notifyChanged() {
    revisionNotifier.value = revisionNotifier.value + 1;
  }

  static String _key(int tmdbId, bool isMovie) => '${tmdbId}_$isMovie';

  static String _entryKey(Map<String, dynamic> e) =>
      _key(e['id'] as int, e['is_movie'] as bool? ?? true);

  static DateTime _addedAt(Map<String, dynamic> e) =>
      DateTime.tryParse(e['added_at'] as String? ?? '') ??
      DateTime.fromMillisecondsSinceEpoch(0);

  /// Pure merge of local and cloud lists.
  ///
  /// - First sync for this user on this device ([lastSyncAt] null): union, and
  ///   push local-only items up (guest list joins the account).
  /// - Later syncs: the cloud wins. A local-only item is kept and pushed only
  ///   if it was added after the last sync (e.g. added offline); older ones
  ///   were removed on another device, so they are dropped.
  @visibleForTesting
  static MyListMergeResult mergeLists({
    required List<Map<String, dynamic>> local,
    required List<Map<String, dynamic>> remote,
    DateTime? lastSyncAt,
  }) {
    final mergedByKey = <String, Map<String, dynamic>>{
      for (final e in remote) _entryKey(e): e,
    };
    final toUpload = <Map<String, dynamic>>[];

    for (final e in local) {
      final key = _entryKey(e);
      if (mergedByKey.containsKey(key)) continue;
      if (lastSyncAt == null || _addedAt(e).isAfter(lastSyncAt)) {
        mergedByKey[key] = e;
        toUpload.add(e);
      }
    }

    final merged = mergedByKey.values.toList()
      ..sort((a, b) => _addedAt(b).compareTo(_addedAt(a)));
    return MyListMergeResult(merged: merged, toUpload: toUpload);
  }

  /// Get all saved items
  Future<List<MediaItem>> getMyList() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final raw = await _getRawList(prefs);
      return raw
          .map(
            (item) =>
                MediaItem.fromJson(item, isMovie: item['is_movie'] ?? true),
          )
          .toList();
    } catch (e) {
      debugPrint('Ignoring unreadable My List data: $e');
      return [];
    }
  }

  /// Check if an item is in the list
  Future<bool> isInList(int tmdbId, {required bool isMovie}) async {
    final list = await getMyList();
    return list.any((item) => item.id == tmdbId && item.isMovie == isMovie);
  }

  /// Add an item to the list (and to Supabase when signed in).
  Future<void> addToList(MediaItem item) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await _getRawList(prefs);

    // Don't add duplicates
    final exists = list.any(
      (entry) => entry['id'] == item.id && entry['is_movie'] == item.isMovie,
    );
    if (exists) return;

    final entry = _itemToJson(item);
    list.insert(0, entry);
    await prefs.setString(_storageKey, json.encode(list));
    await _removePendingDelete(prefs, _key(item.id, item.isMovie));
    _notifyChanged();

    if (SupabaseService.isSignedIn) {
      unawaited(_upsertToCloud([entry]));
    }
  }

  /// Remove an item from the list (and from Supabase when signed in).
  Future<void> removeFromList(int tmdbId, {required bool isMovie}) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await _getRawList(prefs);

    list.removeWhere(
      (entry) => entry['id'] == tmdbId && entry['is_movie'] == isMovie,
    );
    await prefs.setString(_storageKey, json.encode(list));
    _notifyChanged();

    if (SupabaseService.isSignedIn) {
      unawaited(_deleteFromCloud(tmdbId: tmdbId, isMovie: isMovie));
    }
  }

  /// Toggle an item in the list (add if not present, remove if present)
  Future<bool> toggleItem(MediaItem item) async {
    final inList = await isInList(item.id, isMovie: item.isMovie);
    if (inList) {
      await removeFromList(item.id, isMovie: item.isMovie);
      return false; // removed
    } else {
      await addToList(item);
      return true; // added
    }
  }

  /// Clear all saved items locally and on Supabase when signed in.
  Future<void> clearList() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
    _notifyChanged();

    if (SupabaseService.isSignedIn) {
      unawaited(_clearCloud());
    }
  }

  /// Full two-way sync with Supabase. Called by [SupabaseService.syncNow].
  /// Throws on network / Postgrest errors so the caller can report them.
  Future<void> syncWithCloud() async {
    final client = SupabaseService.client;
    final user = SupabaseService.currentUser;
    if (client == null || user == null) return;

    final prefs = await SharedPreferences.getInstance();

    // Retry deletes that failed earlier.
    final pending = prefs.getStringList(_pendingDeletesKey) ?? const [];
    for (final key in pending) {
      final sep = key.lastIndexOf('_');
      final tmdbId = int.tryParse(key.substring(0, sep));
      if (tmdbId == null) continue;
      await client
          .from(_supabaseTable)
          .delete()
          .eq('user_id', user.id)
          .eq('tmdb_id', tmdbId)
          .eq('is_movie', key.substring(sep + 1) == 'true');
    }
    await prefs.remove(_pendingDeletesKey);

    final rows = await client
        .from(_supabaseTable)
        .select()
        .eq('user_id', user.id)
        .order('added_at', ascending: false);

    final remote = <Map<String, dynamic>>[];
    for (final row in (rows as List<dynamic>)) {
      try {
        remote.add(_fromRow(Map<String, dynamic>.from(row)));
      } catch (e) {
        debugPrint('Skipping malformed remote My List row: $e');
      }
    }

    final syncStartedAt = DateTime.now();
    final result = mergeLists(
      local: await _getRawList(prefs),
      remote: remote,
      lastSyncAt: _lastSyncFor(prefs, user.id),
    );

    if (result.toUpload.isNotEmpty) {
      await client
          .from(_supabaseTable)
          .upsert(
            result.toUpload.map((e) => _toRow(e, user.id)).toList(),
            onConflict: _onConflict,
          );
    }

    await prefs.setString(_storageKey, json.encode(result.merged));
    await prefs.setString(
      _lastSyncKey,
      '${user.id}|${syncStartedAt.toIso8601String()}',
    );
    _notifyChanged();
  }

  DateTime? _lastSyncFor(SharedPreferences prefs, String userId) {
    final raw = prefs.getString(_lastSyncKey);
    if (raw == null) return null;
    final parts = raw.split('|');
    if (parts.length != 2 || parts[0] != userId) return null;
    return DateTime.tryParse(parts[1]);
  }

  Future<void> _upsertToCloud(List<Map<String, dynamic>> entries) async {
    final client = SupabaseService.client;
    final user = SupabaseService.currentUser;
    if (client == null || user == null) return;

    try {
      await client
          .from(_supabaseTable)
          .upsert(
            entries.map((e) => _toRow(e, user.id)).toList(),
            onConflict: _onConflict,
          );
      SupabaseService.markSynced();
    } catch (e) {
      // Next full sync pushes it, since added_at is after the last sync.
      debugPrint('Failed to sync My List item to Supabase: $e');
      SupabaseService.markSyncError(
        'Saved locally. Will sync to cloud when connection returns.',
      );
    }
  }

  Future<void> _deleteFromCloud({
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
      debugPrint('Failed to delete My List item from Supabase: $e');
      final prefs = await SharedPreferences.getInstance();
      final pending = prefs.getStringList(_pendingDeletesKey) ?? <String>[];
      final key = _key(tmdbId, isMovie);
      if (!pending.contains(key)) {
        await prefs.setStringList(_pendingDeletesKey, [...pending, key]);
      }
      SupabaseService.markSyncError(
        'Removed locally. Cloud sync will retry automatically.',
      );
    }
  }

  Future<void> _clearCloud() async {
    final client = SupabaseService.client;
    final user = SupabaseService.currentUser;
    if (client == null || user == null) return;

    try {
      await client.from(_supabaseTable).delete().eq('user_id', user.id);
      SupabaseService.markSynced();
    } catch (e) {
      debugPrint('Failed to clear My List on Supabase: $e');
      SupabaseService.markSyncError(
        'Cleared locally. Cloud sync will retry automatically.',
      );
    }
  }

  Future<void> _removePendingDelete(SharedPreferences prefs, String key) async {
    final pending = prefs.getStringList(_pendingDeletesKey);
    if (pending == null || !pending.contains(key)) return;
    await prefs.setStringList(
      _pendingDeletesKey,
      pending.where((k) => k != key).toList(),
    );
  }

  Future<List<Map<String, dynamic>>> _getRawList(
    SharedPreferences prefs,
  ) async {
    final String? jsonStr = prefs.getString(_storageKey);
    if (jsonStr == null || jsonStr.isEmpty) return [];
    return List<Map<String, dynamic>>.from(json.decode(jsonStr));
  }

  Map<String, dynamic> _itemToJson(MediaItem item) {
    return {
      'id': item.id,
      'title': item.title,
      'overview': item.overview,
      'poster_path': item.posterPath,
      'backdrop_path': item.backdropPath,
      'vote_average': item.voteAverage,
      'release_date': item.releaseDate,
      'is_movie': item.isMovie,
      'added_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  static Map<String, dynamic> _toRow(Map<String, dynamic> e, String userId) {
    return {
      'user_id': userId,
      'tmdb_id': e['id'],
      'is_movie': e['is_movie'] ?? true,
      'title': e['title'] ?? 'Unknown',
      'overview': e['overview'] ?? '',
      'poster_path': e['poster_path'],
      'backdrop_path': e['backdrop_path'],
      'vote_average': (e['vote_average'] ?? 0).toDouble(),
      'release_date': e['release_date'] ?? '',
      'added_at': _addedAt(e).toUtc().toIso8601String(),
    };
  }

  static Map<String, dynamic> _fromRow(Map<String, dynamic> row) {
    return {
      'id': row['tmdb_id'] as int,
      'title': row['title'] ?? 'Unknown',
      'overview': row['overview'] ?? '',
      'poster_path': row['poster_path'],
      'backdrop_path': row['backdrop_path'],
      'vote_average': (row['vote_average'] ?? 0).toDouble(),
      'release_date': row['release_date'] ?? '',
      'is_movie': row['is_movie'] as bool? ?? true,
      'added_at': row['added_at'] as String? ?? '',
    };
  }
}
