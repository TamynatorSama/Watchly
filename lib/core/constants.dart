import 'package:flutter_dotenv/flutter_dotenv.dart';

class ApiConstants {
  static const String tmdbBaseUrl = 'https://api.themoviedb.org/3';
  static const String tmdbImageBaseUrl = 'https://image.tmdb.org/t/p/w500';
  static const String tmdbImageDataSaverBaseUrl =
      'https://image.tmdb.org/t/p/w342';
  // Big enough for full-width phone/tablet headers, far smaller than
  // 'original' (often several MB per image).
  static const String tmdbBackdropUrl = 'https://image.tmdb.org/t/p/w1280';

  static String get tmdbApiKey => dotenv.env['TMDB_API_KEY'] ?? '';
}
