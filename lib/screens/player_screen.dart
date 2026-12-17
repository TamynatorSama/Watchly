import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import '../core/theme.dart';
import '../main.dart'; // Import routeObserver
import '../models/media_item.dart';
import '../services/ad_guard.dart';
import '../services/app_settings_service.dart';
import '../services/playback_progress.dart';
import '../services/stream_server.dart';
import '../services/watch_history_service.dart';
import '../widgets/shimmer_loading.dart';

class PlayerScreen extends StatefulWidget {
  final int tmdbId;
  final bool isMovie;
  final int season;
  final int episode;
  final MediaItem? mediaItem; // Optional: for saving to watch history

  /// Continue Watching: play whichever episode was watched last, on any
  /// device, instead of [season]/[episode] if the history says otherwise.
  final bool resumeLatestEpisode;

  const PlayerScreen({
    required this.tmdbId,
    this.isMovie = true,
    this.season = 1,
    this.episode = 1,
    this.mediaItem,
    this.resumeLatestEpisode = false,
    super.key,
  });

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> with RouteAware {
  late final WebViewController _controller;

  /// Null until the user's saved server choice has loaded.
  StreamServer? _server;

  // Current episode; changes when the player's "next" button is used,
  // so switching server keeps you on the same episode.
  late int _season = widget.season;
  late int _episode = widget.episode;

  bool _isLoading = true;
  bool _loadFailed = false;

  // Back/server buttons fade out after a few seconds; a tap brings them back.
  static const _controlsTimeout = Duration(seconds: 4);
  static const _tapChannel = 'WatchlyTap';
  bool _controlsVisible = true;
  Timer? _hideTimer;

  /// Locked: a full-screen layer eats every touch except the padlock.
  bool _locked = false;

  /// The server menu is a route pushed over the player; it must not be
  /// mistaken for leaving the player (which would force portrait).
  bool _menuOpen = false;

  /// Playback starts in landscape; the rotate button switches to portrait.
  bool _portrait = false;

  /// Reports taps inside the page (top frame only; cross-origin iframes
  /// can't be seen, so the corner tap zone is the fallback).
  static const _tapScript = '''
(function () {
  if (window.__watchlyTap) return;
  window.__watchlyTap = true;
  // One message per tap: a touch that doesn't move, or a click that
  // isn't the follow-up of a touch we already reported.
  var last = 0, sx = 0, sy = 0, moved = false;
  var send = function () {
    last = Date.now();
    try { $_tapChannel.postMessage('tap'); } catch (e) {}
  };
  window.addEventListener('touchstart', function (e) {
    var t = e.touches[0];
    sx = t.clientX; sy = t.clientY; moved = false;
  }, true);
  window.addEventListener('touchmove', function (e) {
    var t = e.touches[0];
    if (Math.abs(t.clientX - sx) > 10 || Math.abs(t.clientY - sy) > 10) moved = true;
  }, true);
  window.addEventListener('touchend', function () {
    if (!moved) send();
  }, true);
  window.addEventListener('click', function () {
    if (Date.now() - last > 600) send();
  }, true);
})();
''';

  /// A tap on the video: show the buttons, or hide them if already showing.
  void _toggleControls() {
    if (_controlsVisible) {
      _hideTimer?.cancel();
      if (mounted) setState(() => _controlsVisible = false);
    } else {
      _showControls();
    }
  }

  void _showControls() {
    _hideTimer?.cancel();
    _hideTimer = Timer(_controlsTimeout, () {
      if (mounted) setState(() => _controlsVisible = false);
    });
    if (!_controlsVisible && mounted) {
      setState(() => _controlsVisible = true);
    }
  }

  late final PlaybackProgressTracker _progress = PlaybackProgressTracker(
    item: widget.mediaItem,
    season: () => _season,
    episode: () => _episode,
    server: () => _server?.name,
    onReady: _onVideoReady,
  );

  /// Tries the other server when this one doesn't produce a video.
  late final ServerFallback _fallback = ServerFallback(
    onTryNext: _tryNextServer,
    onAllFailed: _showLoadFailed,
  );

  /// Where the next page load should start playing, in seconds.
  int _startAt = 0;

  @override
  void initState() {
    super.initState();

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..addJavaScriptChannel(
        _tapChannel,
        onMessageReceived: (_) => _toggleControls(),
      )
      ..addJavaScriptChannel(
        PlaybackProgress.channelName,
        onMessageReceived: (m) => _progress.handleMessage(m.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          // Inject the popup blocker as early as possible and keep
          // re-applying while the page loads (it skips itself once set).
          onPageStarted: (String url) => _injectScripts(),
          onProgress: (int progress) => _injectScripts(),
          onPageFinished: (String url) {
            _injectScripts();
            if (mounted) setState(() => _isLoading = false);
          },
          onWebResourceError: (WebResourceError error) {
            debugPrint('WebView Error: ${error.description}');
            // Only the page itself failing matters, not an ad or image.
            if (error.isForMainFrame == true && mounted) _fallback.failed();
          },
          onNavigationRequest: AdGuard.decide,
          onHttpError: (HttpResponseError error) {
            debugPrint('HTTP Error: ${error.response?.statusCode}');
          },
          // Never accept bad certificates; the ones that failed here were
          // ad networks, and accepting them lets anyone tamper with the page.
          onSslAuthError: (SslAuthError error) {
            error.cancel();
          },
          onUrlChange: _onUrlChange,
        ),
      );

    // Android blocks autoplay until the user taps; allow it so the
    // players' autoplay setting works.
    final platform = _controller.platform;
    if (platform is AndroidWebViewController) {
      platform.setMediaPlaybackRequiresUserGesture(false);
    }

    _showControls();
    _start();
  }

  /// Picks up the latest saved position (from any device) before the first
  /// load, and only then records this title as being watched, so an older
  /// local entry can't overwrite a newer position from the cloud.
  Future<void> _start() async {
    final serverFuture = StreamServer.loadPreferred();
    final entry = await WatchHistoryService().refreshEntryFromCloud(
      widget.tmdbId,
      isMovie: widget.isMovie,
    );
    if (widget.resumeLatestEpisode && entry != null && !widget.isMovie) {
      _season = entry.season;
      _episode = entry.episode;
    }
    _startAt =
        entry?.resumePositionFor(season: _season, episode: _episode) ?? 0;
    _saveProgress();
    // The server that last played this title, else the user's default.
    final server = StreamServer.fromName(entry?.server) ?? await serverFuture;
    if (mounted) _load(server);
  }

  /// [fresh] is false for an automatic fallback, so the servers already
  /// tried for this episode aren't tried again.
  void _load(StreamServer server, {bool fresh = true}) {
    // Reloading or switching server carries on from where playback got to.
    if (_progress.positionSeconds > 0) _startAt = _progress.positionSeconds;
    setState(() {
      _server = server;
      _isLoading = true;
      _loadFailed = false;
    });
    final url = server.url(
      tmdbId: widget.tmdbId,
      isMovie: widget.isMovie,
      season: _season,
      episode: _episode,
      autoPlayNext: AppSettingsService.current.autoPlayNext,
      startAtSeconds: _startAt,
    );
    _fallback.start(server, fresh: fresh);
    _controller.loadRequest(Uri.parse(url));
  }

  void _tryNextServer(StreamServer next) {
    if (!mounted) return;
    final failed = _server?.label ?? 'This server';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text("$failed isn't playing this. Trying ${next.label}…"),
          duration: const Duration(seconds: 3),
        ),
      );
    _load(next, fresh: false);
  }

  void _showLoadFailed() {
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _loadFailed = true;
    });
  }

  void _onVideoReady() {
    _fallback.ready();
    if (_loadFailed && mounted) setState(() => _loadFailed = false);
  }

  void _switchServer(StreamServer server) {
    server.savePreferred();
    _load(server);
  }

  void _injectScripts() {
    _controller.runJavaScript(AdGuard.script).catchError((_) {});
    _controller.runJavaScript(_tapScript).catchError((_) {});
    _controller
        .runJavaScript(PlaybackProgress.injection(_startAt))
        .catchError((_) {});
  }

  void _saveProgress() {
    final item = widget.mediaItem;
    if (item == null) return;
    WatchHistoryService().addToHistory(
      item,
      season: _season,
      episode: _episode,
    );
  }

  /// Keeps watch history in sync when the player moves to another episode.
  /// Player URLs look like /tv/{tmdbId}/{season}/{episode}.
  void _onUrlChange(UrlChange change) {
    if (widget.isMovie) return;
    final uri = Uri.tryParse(change.url ?? '');
    if (uri == null || !AdGuard.isAllowedHost(uri.host)) return;

    final segments = uri.pathSegments;
    if (segments.length < 4 ||
        segments[0] != 'tv' ||
        segments[1] != '${widget.tmdbId}') {
      return;
    }
    final season = int.tryParse(segments[2]);
    final episode = int.tryParse(segments[3]);
    if (season == null || episode == null) return;
    if (season == _season && episode == _episode) return;

    debugPrint('Episode changed: S$season E$episode');
    _progress.resetForNewVideo();
    _startAt = 0;
    _controller
        .runJavaScript(PlaybackProgress.cancelStartAt)
        .catchError((_) {});
    _season = season;
    _episode = episode;
    _saveProgress();
    // The player moved on by itself: check the new episode plays too.
    final server = _server;
    if (server != null) _fallback.start(server);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    routeObserver.subscribe(this, ModalRoute.of(context)!);
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    _hideTimer?.cancel();
    _fallback.dispose();
    _progress.dispose();
    _exitPlayerMode();
    super.dispose();
  }

  @override
  void didPush() {
    // Allow all orientations and hide system UI
    _enterPlayerMode();
  }

  @override
  void didPopNext() {
    _enterPlayerMode();
  }

  @override
  void didPop() {
    _exitPlayerMode();
  }

  @override
  void didPushNext() {
    if (_menuOpen) return;
    _exitPlayerMode();
  }

  /// Apply the player's orientation (landscape by default) and hide system UI
  void _enterPlayerMode() {
    SystemChrome.setPreferredOrientations(
      _portrait
          ? [DeviceOrientation.portraitUp]
          : [
              DeviceOrientation.landscapeRight,
              DeviceOrientation.landscapeLeft,
            ],
    );
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  /// Lock to portrait and restore system UI
  void _exitPlayerMode() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_locked,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          _exitPlayerMode();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            // WebView fills the entire screen
            Positioned.fill(child: WebViewWidget(controller: _controller)),

            if (_loadFailed) Positioned.fill(child: _buildLoadFailed()),

            // Loading Shimmer
            if (_isLoading) const Positioned.fill(child: PlayerShimmer()),

            // Tap zone to bring the buttons back when they're hidden.
            if (!_controlsVisible && !_locked)
              Positioned(
                top: 0,
                left: 0,
                width: 160,
                height: 90,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _showControls,
                ),
              ),

            // While locked, swallow all touches (a tap just reveals the padlock).
            if (_locked)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _toggleControls,
                ),
              ),

            // Back + server buttons: fade out after a few seconds.
            Positioned(
              top: 16,
              left: 16,
              child: SafeArea(
                child: IgnorePointer(
                  ignoring: !_controlsVisible,
                  child: AnimatedOpacity(
                    opacity: _controlsVisible ? 1 : 0,
                    duration: const Duration(milliseconds: 250),
                    child: Row(
                      children: [
                        if (!_locked) ...[
                          _circleButton(
                            Icons.arrow_back,
                            () => Navigator.pop(context),
                          ),
                          const SizedBox(width: 10),
                          _buildServerButton(),
                          const SizedBox(width: 10),
                          _circleButton(
                            _portrait
                                ? Icons.stay_current_landscape
                                : Icons.stay_current_portrait,
                            _toggleOrientation,
                          ),
                          const SizedBox(width: 10),
                        ],
                        _circleButton(
                          _locked ? Icons.lock : Icons.lock_open,
                          () {
                            setState(() => _locked = !_locked);
                            _showControls();
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _toggleOrientation() {
    setState(() => _portrait = !_portrait);
    _enterPlayerMode();
    _showControls();
  }

  Widget _circleButton(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.6),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 22),
      ),
    );
  }

  Widget _buildServerButton() {
    final current = _server;
    return PopupMenuButton<StreamServer>(
      tooltip: 'Switch server',
      color: AppTheme.backgroundSecondary,
      onOpened: () {
        _menuOpen = true;
        _hideTimer?.cancel(); // keep the buttons while the menu is open
      },
      onCanceled: () {
        _menuOpen = false;
        _showControls();
      },
      onSelected: (server) {
        _menuOpen = false;
        _showControls();
        _switchServer(server);
      },
      itemBuilder: (context) => [
        for (final server in StreamServer.values)
          PopupMenuItem(
            value: server,
            child: Row(
              children: [
                Icon(
                  server == current
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 18,
                  color: server == current
                      ? AppTheme.primaryAccent
                      : AppTheme.textSecondary,
                ),
                const SizedBox(width: 10),
                Text(server.label),
              ],
            ),
          ),
      ],
      child: Container(
        height: 40,
        padding: const EdgeInsets.only(left: 12, right: 6),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.dns_rounded, color: Colors.white, size: 18),
            const SizedBox(width: 6),
            Text(
              current?.label ?? 'Server',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Icon(Icons.arrow_drop_down, color: Colors.white, size: 20),
          ],
        ),
      ),
    );
  }

  /// Shown when the current server can't be reached.
  Widget _buildLoadFailed() {
    final others = StreamServer.values.where((s) => s != _server);
    return Container(
      color: Colors.black,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            color: AppTheme.textSecondary,
            size: 48,
          ),
          const SizedBox(height: 12),
          Text(
            "${_server?.label ?? 'This server'} isn't loading.",
            style: const TextStyle(color: Colors.white, fontSize: 16),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton(
                onPressed: () => _load(_server!),
                child: const Text('Retry'),
              ),
              for (final server in others)
                ElevatedButton(
                  onPressed: () => _switchServer(server),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                  ),
                  child: Text('Try ${server.label}'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
