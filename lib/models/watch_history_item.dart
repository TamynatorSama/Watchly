import 'dart:convert';
import 'media_item.dart';

class WatchHistoryItem {
  final int tmdbId;
  final String title;
  final String? posterPath;
  final String? backdropPath;
  final double voteAverage;
  final String releaseDate;
  final bool isMovie;
  final int season; // For TV shows
  final int episode; // For TV shows
  final DateTime lastWatched;

  WatchHistoryItem({
    required this.tmdbId,
    required this.title,
    this.posterPath,
    this.backdropPath,
    required this.voteAverage,
    required this.releaseDate,
    required this.isMovie,
    this.season = 1,
    this.episode = 1,
    DateTime? lastWatched,
  }) : lastWatched = lastWatched ?? DateTime.now();

  /// Create from a MediaItem (when user starts watching)
  factory WatchHistoryItem.fromMediaItem(
    MediaItem item, {
    int season = 1,
    int episode = 1,
  }) {
    return WatchHistoryItem(
      tmdbId: item.id,
      title: item.title,
      posterPath: item.posterPath,
      backdropPath: item.backdropPath,
      voteAverage: item.voteAverage,
      releaseDate: item.releaseDate,
      isMovie: item.isMovie,
      season: season,
      episode: episode,
    );
  }

  /// Convert back to a MediaItem for UI display
  MediaItem toMediaItem() {
    return MediaItem(
      id: tmdbId,
      title: title,
      overview: '', // Not stored in history
      posterPath: posterPath,
      backdropPath: backdropPath,
      voteAverage: voteAverage,
      releaseDate: releaseDate,
      isMovie: isMovie,
    );
  }

  /// Serialize to JSON for SharedPreferences
  Map<String, dynamic> toJson() {
    return {
      'tmdbId': tmdbId,
      'title': title,
      'posterPath': posterPath,
      'backdropPath': backdropPath,
      'voteAverage': voteAverage,
      'releaseDate': releaseDate,
      'isMovie': isMovie,
      'season': season,
      'episode': episode,
      'lastWatched': lastWatched.toIso8601String(),
    };
  }

  /// Deserialize from JSON
  factory WatchHistoryItem.fromJson(Map<String, dynamic> json) {
    return WatchHistoryItem(
      tmdbId: json['tmdbId'] as int,
      title: json['title'] as String,
      posterPath: json['posterPath'] as String?,
      backdropPath: json['backdropPath'] as String?,
      voteAverage: (json['voteAverage'] as num).toDouble(),
      releaseDate: json['releaseDate'] as String,
      isMovie: json['isMovie'] as bool,
      season: json['season'] as int? ?? 1,
      episode: json['episode'] as int? ?? 1,
      lastWatched: DateTime.parse(json['lastWatched'] as String),
    );
  }

  /// Encode list to JSON string for storage
  static String encodeList(List<WatchHistoryItem> items) {
    return jsonEncode(items.map((item) => item.toJson()).toList());
  }

  /// Decode list from JSON string
  static List<WatchHistoryItem> decodeList(String jsonStr) {
    final List<dynamic> decoded = jsonDecode(jsonStr) as List<dynamic>;
    return decoded
        .map((item) => WatchHistoryItem.fromJson(item as Map<String, dynamic>))
        .toList();
  }
}
