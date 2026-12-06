import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/media_item.dart';

class MyListService {
  static const String _storageKey = 'my_list';

  /// Incremented whenever My List is modified so screens stay in sync.
  static final ValueNotifier<int> revisionNotifier = ValueNotifier<int>(0);

  static void _notifyChanged() {
    revisionNotifier.value = revisionNotifier.value + 1;
  }

  /// Get all saved items
  Future<List<MediaItem>> getMyList() async {
    final prefs = await SharedPreferences.getInstance();
    final String? jsonStr = prefs.getString(_storageKey);
    if (jsonStr == null || jsonStr.isEmpty) return [];

    try {
      final List<dynamic> decoded = json.decode(jsonStr);
      return decoded
          .map((item) =>
              MediaItem.fromJson(item, isMovie: item['is_movie'] ?? true))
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

  /// Add an item to the list
  Future<void> addToList(MediaItem item) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await _getRawList(prefs);

    // Don't add duplicates
    final exists = list.any(
      (entry) => entry['id'] == item.id && entry['is_movie'] == item.isMovie,
    );
    if (exists) return;

    list.insert(0, _itemToJson(item));
    await prefs.setString(_storageKey, json.encode(list));
    _notifyChanged();
  }

  /// Remove an item from the list
  Future<void> removeFromList(int tmdbId, {required bool isMovie}) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await _getRawList(prefs);

    list.removeWhere(
      (entry) => entry['id'] == tmdbId && entry['is_movie'] == isMovie,
    );
    await prefs.setString(_storageKey, json.encode(list));
    _notifyChanged();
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

  /// Clear all saved items from My List
  Future<void> clearList() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
    _notifyChanged();
  }

  Future<List<Map<String, dynamic>>> _getRawList(SharedPreferences prefs) async {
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
    };
  }
}
