import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/watch_history_item.dart';
import '../models/media_item.dart';

class WatchHistoryService {
  static const String _storageKey = 'watch_history';
  static const int _maxHistoryItems = 50;

  /// Get all watch history items, sorted by most recently watched first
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

  /// Add or update a watch history entry
  /// If the movie/show already exists in history, it updates the timestamp (and episode for TV)
  Future<void> addToHistory(
    MediaItem item, {
    int season = 1,
    int episode = 1,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final history = await getWatchHistory();

    // Remove existing entry for this item if it exists
    history.removeWhere(
      (h) => h.tmdbId == item.id && h.isMovie == item.isMovie,
    );

    // Add new entry at the beginning
    final newEntry = WatchHistoryItem.fromMediaItem(
      item,
      season: season,
      episode: episode,
    );
    history.insert(0, newEntry);

    // Trim to max size
    final trimmed = history.take(_maxHistoryItems).toList();

    await prefs.setString(_storageKey, WatchHistoryItem.encodeList(trimmed));
  }

  /// Remove a specific item from history
  Future<void> removeFromHistory(int tmdbId, {required bool isMovie}) async {
    final prefs = await SharedPreferences.getInstance();
    final history = await getWatchHistory();

    history.removeWhere((h) => h.tmdbId == tmdbId && h.isMovie == isMovie);
    await prefs.setString(_storageKey, WatchHistoryItem.encodeList(history));
  }

  /// Clear all watch history
  Future<void> clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }

  /// Get a specific history entry (useful for checking last watched episode)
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
