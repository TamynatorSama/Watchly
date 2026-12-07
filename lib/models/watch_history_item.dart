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

  /// Where playback stopped in [season]/[episode] (or the movie), in seconds.
  final int positionSeconds;

  /// Runtime of that video in seconds, or 0 if the player never reported it.
  final int durationSeconds;

  /// [StreamServer.name] that last played this title, or null if unknown.
  final String? server;

  /// The episode watched before [season]/[episode] and where it stopped, so
  /// skipping ahead and coming straight back still resumes it. Null for
  /// movies and for shows with only one episode watched.
  final int? prevSeason;
  final int? prevEpisode;
  final int prevPositionSeconds;
  final int prevDurationSeconds;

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
    this.positionSeconds = 0,
    this.durationSeconds = 0,
    this.server,
    this.prevSeason,
    this.prevEpisode,
    this.prevPositionSeconds = 0,
    this.prevDurationSeconds = 0,
    DateTime? lastWatched,
  }) : lastWatched = lastWatched ?? DateTime.now();

  /// Create from a MediaItem (when user starts watching)
  factory WatchHistoryItem.fromMediaItem(
    MediaItem item, {
    int season = 1,
    int episode = 1,
    int positionSeconds = 0,
    int durationSeconds = 0,
    String? server,
    int? prevSeason,
    int? prevEpisode,
    int prevPositionSeconds = 0,
    int prevDurationSeconds = 0,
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
      positionSeconds: positionSeconds,
      durationSeconds: durationSeconds,
      server: server,
      prevSeason: prevSeason,
      prevEpisode: prevEpisode,
      prevPositionSeconds: prevPositionSeconds,
      prevDurationSeconds: prevDurationSeconds,
    );
  }

  /// Seconds to resume [season]/[episode] from, or null to start at the top:
  /// an episode with no saved position, barely started, or practically
  /// finished. Checks the current episode, then the previous one.
  int? resumePositionFor({int season = 1, int episode = 1}) {
    if (isMovie || (season == this.season && episode == this.episode)) {
      return _resumable(positionSeconds, durationSeconds);
    }
    if (season == prevSeason && episode == prevEpisode) {
      return _resumable(prevPositionSeconds, prevDurationSeconds);
    }
    return null;
  }

  static int? _resumable(int position, int duration) {
    if (position < 10) return null;
    if (duration > 0 && position >= duration * 0.95) return null;
    return position;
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
      'positionSeconds': positionSeconds,
      'durationSeconds': durationSeconds,
      'server': server,
      'prevSeason': prevSeason,
      'prevEpisode': prevEpisode,
      'prevPositionSeconds': prevPositionSeconds,
      'prevDurationSeconds': prevDurationSeconds,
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
      positionSeconds: (json['positionSeconds'] as num?)?.toInt() ?? 0,
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      server: json['server'] as String?,
      prevSeason: (json['prevSeason'] as num?)?.toInt(),
      prevEpisode: (json['prevEpisode'] as num?)?.toInt(),
      prevPositionSeconds: (json['prevPositionSeconds'] as num?)?.toInt() ?? 0,
      prevDurationSeconds: (json['prevDurationSeconds'] as num?)?.toInt() ?? 0,
      lastWatched: DateTime.parse(json['lastWatched'] as String),
    );
  }

  /// Stable identifier for deduplicating a movie or TV show across devices.
  String get uniqueKey => '${isMovie ? 'm' : 't'}_$tmdbId';

  /// Serialize to a Supabase `watch_history` table row.
  Map<String, dynamic> toSupabaseRow(String userId) {
    return {
      'user_id': userId,
      'tmdb_id': tmdbId,
      'is_movie': isMovie,
      'title': title,
      'poster_path': posterPath,
      'backdrop_path': backdropPath,
      'vote_average': voteAverage,
      'release_date': releaseDate,
      'season': season,
      'episode': episode,
      'position_seconds': positionSeconds,
      'duration_seconds': durationSeconds,
      'server': server,
      'prev_season': prevSeason,
      'prev_episode': prevEpisode,
      'prev_position_seconds': prevPositionSeconds,
      'prev_duration_seconds': prevDurationSeconds,
      'last_watched': lastWatched.toUtc().toIso8601String(),
    };
  }

  /// Deserialize from a Supabase `watch_history` table row.
  factory WatchHistoryItem.fromSupabaseRow(Map<String, dynamic> row) {
    return WatchHistoryItem(
      tmdbId: (row['tmdb_id'] as num).toInt(),
      title: (row['title'] as String?) ?? '',
      posterPath: row['poster_path'] as String?,
      backdropPath: row['backdrop_path'] as String?,
      voteAverage: (row['vote_average'] as num?)?.toDouble() ?? 0.0,
      releaseDate: (row['release_date'] as String?) ?? '',
      isMovie: (row['is_movie'] as bool?) ?? true,
      season: (row['season'] as num?)?.toInt() ?? 1,
      episode: (row['episode'] as num?)?.toInt() ?? 1,
      positionSeconds: (row['position_seconds'] as num?)?.toInt() ?? 0,
      durationSeconds: (row['duration_seconds'] as num?)?.toInt() ?? 0,
      server: row['server'] as String?,
      prevSeason: (row['prev_season'] as num?)?.toInt(),
      prevEpisode: (row['prev_episode'] as num?)?.toInt(),
      prevPositionSeconds: (row['prev_position_seconds'] as num?)?.toInt() ?? 0,
      prevDurationSeconds: (row['prev_duration_seconds'] as num?)?.toInt() ?? 0,
      lastWatched: DateTime.parse(row['last_watched'] as String).toLocal(),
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
