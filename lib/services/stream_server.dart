import 'dart:async';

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

  /// The server saved under [name], or null.
  static StreamServer? fromName(String? name) {
    for (final s in values) {
      if (s.name == name) return s;
    }
    return null;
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

/// Moves on to the next server when one can't play the current episode.
///
/// Call [start] on every load and [ready] once the page reports a video.
/// If [ready] doesn't come within [timeout], or [failed] is called, it
/// hands the next untried server to [onTryNext]; once every server has had
/// a turn it calls [onAllFailed]. It never moves to another episode.
class ServerFallback {
  ServerFallback({
    required this.onTryNext,
    required this.onAllFailed,
    this.timeout = const Duration(seconds: 20),
  });

  final void Function(StreamServer next) onTryNext;
  final void Function() onAllFailed;
  final Duration timeout;

  final Set<StreamServer> _tried = {};
  StreamServer? _current;
  Timer? _timer;

  /// Waiting on [ready] for the current load.
  bool get isWaiting => _timer != null;

  /// A load of [server] began. [fresh] (a new episode, or a load the user
  /// asked for) gives every server a turn again; a fallback load passes
  /// false so the servers already tried aren't retried.
  void start(StreamServer server, {bool fresh = true}) {
    if (fresh) _tried.clear();
    _tried.add(server);
    _current = server;
    _timer?.cancel();
    _timer = Timer(timeout, failed);
  }

  /// The page has a video for the current episode.
  void ready() {
    _timer?.cancel();
    _timer = null;
  }

  /// The current server couldn't load the episode.
  void failed() {
    if (_current == null) return;
    _timer?.cancel();
    _timer = null;
    final next = StreamServer.values.where((s) => !_tried.contains(s));
    if (next.isEmpty) {
      onAllFailed();
    } else {
      onTryNext(next.first);
    }
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }
}
