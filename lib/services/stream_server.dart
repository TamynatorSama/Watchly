import 'package:shared_preferences/shared_preferences.dart';

/// Embed providers the player can load titles from.
///
/// To add one: add a value here with its domain, then its URL format
/// in [url]. The ad guard automatically allows its domain.
enum StreamServer {
  vidLink('VidLink', 'vidlink.pro'),
  vidy('Vidy', 'vidy.st');

  const StreamServer(this.label, this.host);

  final String label;

  /// Domain the player page lives on (subdomains are allowed too).
  final String host;

  // App accent colour (no '#'), passed to players that support theming.
  static const _accent = '8F5CF2';
  static const _accentDark = '2A1B4E';

  String url({
    required int tmdbId,
    required bool isMovie,
    int season = 1,
    int episode = 1,
    bool autoPlayNext = true,
    int startAtSeconds = 0,
  }) {
    // Vidy has no start parameter; the injected progress script seeks it.
    final startAt = startAtSeconds > 0 ? '&startAt=$startAtSeconds' : '';
    final path = isMovie ? 'movie/$tmdbId' : 'tv/$tmdbId/$season/$episode';
    return switch (this) {
      StreamServer.vidLink =>
        'https://vidlink.pro/$path?primaryColor=$_accent&secondaryColor=$_accentDark'
            '&autoplay=true&icons=vid&title=true&poster=true'
            '${isMovie ? '' : '&nextbutton=true'}$startAt',
      StreamServer.vidy =>
        'https://www.vidy.st/$path?color=$_accent&autoplay=true'
            '${isMovie ? '' : '&nextEpisode=true&episodeSelector=true&autoplayNextEpisode=$autoPlayNext'}',
    };
  }

  static const _prefsKey = 'preferred_stream_server';

  /// Last server the user picked, or the first one.
  static Future<StreamServer> loadPreferred() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefsKey);
    return StreamServer.values.firstWhere(
      (s) => s.name == saved,
      orElse: () => StreamServer.values.first,
    );
  }

  Future<void> savePreferred() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, name);
  }
}
