import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/constants.dart';
import '../models/media_item.dart';
import '../models/genre.dart';
import '../models/cast_member.dart';

class TmdbService {
  // One shared instance so every screen reuses the same HTTP connection.
  static final TmdbService _instance = TmdbService._();
  factory TmdbService() => _instance;
  TmdbService._();

  final http.Client _client = http.Client();

  Map<String, String> get _headers => {
    'Authorization': 'Bearer ${ApiConstants.tmdbApiKey}',
    'accept': 'application/json',
  };

  /// GETs a TMDB endpoint. Query values are URL-encoded for us.
  Future<Map<String, dynamic>> _get(
    String path, {
    Map<String, String>? query,
  }) async {
    final uri = Uri.parse(
      '${ApiConstants.tmdbBaseUrl}$path',
    ).replace(queryParameters: query);
    final response = await _client
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw Exception('TMDB $path failed (${response.statusCode})');
    }
    return json.decode(response.body) as Map<String, dynamic>;
  }

  static String _type(bool isMovie) => isMovie ? 'movie' : 'tv';

  static List<MediaItem> _mediaList(dynamic results, {required bool isMovie}) {
    return (results as List? ?? [])
        .map((json) => MediaItem.fromJson(json, isMovie: isMovie))
        .toList();
  }

  Future<List<MediaItem>> getTrending({bool isMovie = true}) async {
    final data = await _get('/trending/${_type(isMovie)}/day');
    return _mediaList(data['results'], isMovie: isMovie);
  }

  Future<List<MediaItem>> getPopular({bool isMovie = true}) async {
    final data = await _get('/${_type(isMovie)}/popular');
    return _mediaList(data['results'], isMovie: isMovie);
  }

  Future<List<Genre>> getGenres({bool isMovie = true}) async {
    final data = await _get('/genre/${_type(isMovie)}/list');
    return (data['genres'] as List? ?? [])
        .map((json) => Genre.fromJson(json))
        .toList();
  }

  Future<List<MediaItem>> getByGenre(int genreId, {bool isMovie = true}) async {
    final data = await _get(
      '/discover/${_type(isMovie)}',
      query: {'with_genres': '$genreId'},
    );
    return _mediaList(data['results'], isMovie: isMovie);
  }

  Future<List<MediaItem>> search(String query) async {
    final data = await _get('/search/multi', query: {'query': query});
    return (data['results'] as List? ?? [])
        .where(
          (item) => item['media_type'] == 'movie' || item['media_type'] == 'tv',
        )
        .map(
          (json) =>
              MediaItem.fromJson(json, isMovie: json['media_type'] == 'movie'),
        )
        .toList();
  }

  /// Get cast and crew for a movie or TV show
  /// Returns a map with 'cast' and 'directors' keys
  Future<Map<String, dynamic>> getCredits(int id, {bool isMovie = true}) async {
    final data = await _get('/${_type(isMovie)}/$id/credits');

    final cast = (data['cast'] as List? ?? [])
        .map((json) => CastMember.fromCastJson(json))
        .take(10) // Top 10 cast members
        .toList();

    final crew = (data['crew'] as List?) ?? [];
    // Find the director(s)
    final directors = crew
        .where((c) => c['job'] == 'Director')
        .map((json) => CastMember.fromCrewJson(json))
        .toList();

    // For TV shows, also check for "Creator" if no director found
    if (directors.isEmpty && !isMovie) {
      final creators = crew
          .where(
            (c) =>
                c['job'] == 'Executive Producer' ||
                c['department'] == 'Writing',
          )
          .take(2)
          .map((json) => CastMember.fromCrewJson(json))
          .toList();
      return {'cast': cast, 'directors': creators};
    }

    return {'cast': cast, 'directors': directors};
  }

  /// Get similar movies or TV shows
  Future<List<MediaItem>> getSimilar(int id, {bool isMovie = true}) async {
    final data = await _get('/${_type(isMovie)}/$id/similar');
    return _mediaList(data['results'], isMovie: isMovie).take(10).toList();
  }

  /// Runtime in minutes (per episode for TV) and the storyline.
  Future<({int runtime, String overview})> getDetails(
    int id, {
    bool isMovie = true,
  }) async {
    final data = await _get('/${_type(isMovie)}/$id');
    int runtime = 0;
    if (isMovie) {
      runtime = (data['runtime'] as int?) ?? 0;
    } else {
      final runtimes = data['episode_run_time'] as List?;
      if (runtimes != null && runtimes.isNotEmpty) {
        runtime = runtimes.first as int;
      }
    }
    return (runtime: runtime, overview: (data['overview'] as String?) ?? '');
  }

  /// Get reviews for a movie or TV show
  Future<List<Map<String, dynamic>>> getReviews(
    int id, {
    bool isMovie = true,
  }) async {
    final data = await _get('/${_type(isMovie)}/$id/reviews');
    return (data['results'] as List? ?? [])
        .take(10)
        .map(
          (r) => {
            'author': r['author'] ?? 'Anonymous',
            'rating': r['author_details']?['rating'],
            'content': r['content'] ?? '',
            'created_at': r['created_at'] ?? '',
            'avatar_path': r['author_details']?['avatar_path'],
          },
        )
        .toList();
  }

  /// Get TV show details including seasons info
  Future<Map<String, dynamic>> getTvDetails(int id) async {
    final data = await _get('/tv/$id');
    final seasons = (data['seasons'] as List? ?? [])
        .where((s) => ((s['season_number'] as int?) ?? 0) > 0) // Skip specials
        .map(
          (s) => <String, dynamic>{
            'season_number': s['season_number'],
            'name': s['name'],
            'episode_count': s['episode_count'],
          },
        )
        .toList();
    return {
      'number_of_seasons': data['number_of_seasons'] ?? 1,
      'seasons': seasons,
    };
  }

  /// Get episodes for a specific season of a TV show
  Future<List<Map<String, dynamic>>> getSeasonEpisodes(
    int tvId,
    int seasonNumber,
  ) async {
    final data = await _get('/tv/$tvId/season/$seasonNumber');
    return (data['episodes'] as List? ?? [])
        .map(
          (e) => <String, dynamic>{
            'episode_number': e['episode_number'],
            'name': e['name'] ?? 'Episode ${e['episode_number']}',
            'overview': e['overview'] ?? '',
            'still_path': e['still_path'],
            'runtime': e['runtime'] ?? 0,
          },
        )
        .toList();
  }
}
