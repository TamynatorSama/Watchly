import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_windows/webview_windows.dart' as win_wv;
import '../../core/platform_utils.dart';
import '../../core/theme.dart';
import '../../models/media_item.dart';
import '../../services/ad_guard.dart';
import '../../services/app_settings_service.dart';
import '../../services/playback_progress.dart';
import '../../services/stream_server.dart';
import '../../services/watch_history_service.dart';
import '../../widgets/shimmer_loading.dart';

/// PC-first theater player:
/// - Windows: Embedded Edge WebView2 via `webview_windows` with AdGuard script
///   and native popup blocking.
/// - macOS: Embedded `webview_flutter` with AdGuard navigation + JS guard.
/// - Linux / Web: Desktop browser launcher with server switcher and episode controls.
class PcPlayerScreen extends StatefulWidget {
  final int tmdbId;
  final bool isMovie;
  final int season;
  final int episode;
  final MediaItem? mediaItem;

  /// Continue Watching: play whichever episode was watched last, on any
  /// device, instead of [season]/[episode] if the history says otherwise.
  final bool resumeLatestEpisode;

  const PcPlayerScreen({
    required this.tmdbId,
    this.isMovie = true,
    this.season = 1,
    this.episode = 1,
    this.mediaItem,
    this.resumeLatestEpisode = false,
    super.key,
  });

  @override
  State<PcPlayerScreen> createState() => _PcPlayerScreenState();
}

class _PcPlayerScreenState extends State<PcPlayerScreen> {
  /// Native channel in windows/runner/flutter_window.cpp that turns the
  /// app window itself fullscreen (borderless, covering the taskbar).
  static const _windowChannel = MethodChannel('watchly/window');

  StreamServer? _server;
  late int _season = widget.season;
  late int _episode = widget.episode;

  bool _isLoading = true;
  bool _loadFailed = false;
  String? _errorMessage;

  // Windows WebView2 controller
  win_wv.WebviewController? _winController;
  bool _winInitStarted = false;
  bool _winReady = false;
  StreamSubscription<win_wv.LoadingState>? _winLoadingSub;
  StreamSubscription<String>? _winUrlSub;
  StreamSubscription<bool>? _winFullScreenSub;
  StreamSubscription<dynamic>? _winMessageSub;

  late final PlaybackProgressTracker _progress = PlaybackProgressTracker(
    item: widget.mediaItem,
    season: () => _season,
    episode: () => _episode,
    server: () => _server?.name,
    onReady: _onVideoReady,
  );

  /// Tries the other server when this one doesn't produce a video.
  /// Only for the embedded players; Linux / Web can't see the page.
  late final ServerFallback _fallback = ServerFallback(
    onTryNext: _tryNextServer,
    onAllFailed: _showLoadFailed,
  );

  bool get _embedded => PlatformUtils.isWindows || PlatformUtils.isMacOS;

  /// Where the next page load should start playing, in seconds.
  int _startAt = 0;

  /// True while the video inside the WebView is in fullscreen.
  bool _isFullScreen = false;

  /// In fullscreen, the cursor hides after the mouse sits still this long.
  static const _cursorIdleDelay = Duration(seconds: 3);
  Timer? _cursorIdleTimer;
  bool _cursorHidden = false;

  // macOS webview_flutter controller
  WebViewController? _macController;

  @override
  void initState() {
    super.initState();
    _initPlatformPlayer();
  }

  Future<void> _initPlatformPlayer() async {
    final preferredFuture = StreamServer.loadPreferred();
    // Pick up the latest position (from any device) before recording this
    // title as watched, so an older local entry can't overwrite it.
    final entry = await WatchHistoryService().refreshEntryFromCloud(
      widget.tmdbId,
      isMovie: widget.isMovie,
    );
    if (widget.resumeLatestEpisode && entry != null && !widget.isMovie) {
      // The top bar shows the episode, so rebuild with it.
      if (mounted) {
        setState(() {
          _season = entry.season;
          _episode = entry.episode;
        });
      }
    }
    _startAt =
        entry?.resumePositionFor(season: _season, episode: _episode) ?? 0;
    _saveProgress();
    // The server that last played this title, else the user's default.
    final preferred =
        StreamServer.fromName(entry?.server) ?? await preferredFuture;
    if (!mounted) return;
    setState(() => _server = preferred);

    if (PlatformUtils.isWindows) {
      await _initWindowsWebView(preferred);
    } else if (PlatformUtils.isMacOS) {
      _initMacWebView(preferred);
    } else {
      // Linux / Web fallback
      setState(() => _isLoading = false);
    }
  }

  Future<void> _initWindowsWebView(StreamServer server) async {
    final controller = win_wv.WebviewController();
    _winController = controller;
    _winInitStarted = true;

    try {
      await controller.initialize();
      await controller.setBackgroundColor(Colors.black);
      await controller.setPopupWindowPolicy(
        win_wv.WebviewPopupWindowPolicy.deny,
      );
      await controller.addScriptToExecuteOnDocumentCreated(AdGuard.script);

      _winLoadingSub = controller.loadingState.listen((state) {
        if (!mounted) return;
        if (state == win_wv.LoadingState.navigationCompleted) {
          controller.executeScript(AdGuard.script).catchError((_) {});
          controller.executeScript(_progressScript()).catchError((_) {});
          setState(() => _isLoading = false);
        } else if (state == win_wv.LoadingState.loading) {
          setState(() => _isLoading = true);
        }
      });

      _winUrlSub = controller.url.listen(_handleUrlChanged);
      _winMessageSub = controller.webMessage.listen(
        _progress.handleMessage,
        onError: (Object _) {},
      );

      // The player's fullscreen button only fills the WebView; follow it
      // with the app window so the video covers the whole screen.
      _winFullScreenSub = controller.containsFullScreenElementChanged.listen(
        _setFullScreen,
      );

      if (!mounted) return;
      setState(() => _winReady = true);
      await _loadUrl(server);
    } catch (e) {
      debugPrint('Windows WebView2 init failed: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadFailed = true;
        _errorMessage =
            'Embedded WebView2 could not start. Make sure Microsoft Edge WebView2 Runtime is installed, or open the stream in your browser.';
      });
    }
  }

  void _initMacWebView(StreamServer server) {
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..addJavaScriptChannel(
        PlaybackProgress.channelName,
        onMessageReceived: (m) => _progress.handleMessage(m.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) => _injectMacAdGuard(),
          onProgress: (_) => _injectMacAdGuard(),
          onPageFinished: (_) {
            _injectMacAdGuard();
            if (mounted) setState(() => _isLoading = false);
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame == true && mounted) _fallback.failed();
          },
          onNavigationRequest: AdGuard.decide,
          onSslAuthError: (error) => error.cancel(),
          onUrlChange: (change) => _handleUrlChanged(change.url ?? ''),
        ),
      );
    _macController = controller;
    _loadUrl(server);
  }

  void _injectMacAdGuard() {
    _macController?.runJavaScript(AdGuard.script).catchError((_) {});
    _macController?.runJavaScript(_progressScript()).catchError((_) {});
  }

  String _progressScript() => PlaybackProgress.injection(_startAt);

  String _currentUrl(StreamServer server) {
    return server.url(
      tmdbId: widget.tmdbId,
      isMovie: widget.isMovie,
      season: _season,
      episode: _episode,
      autoPlayNext: AppSettingsService.current.autoPlayNext,
      startAtSeconds: _startAt,
    );
  }

  /// [fresh] is false for an automatic fallback, so the servers already
  /// tried for this episode aren't tried again.
  Future<void> _loadUrl(StreamServer server, {bool fresh = true}) async {
    // Reloading or switching server carries on from where playback got to.
    if (_progress.positionSeconds > 0) _startAt = _progress.positionSeconds;
    setState(() {
      _server = server;
      _isLoading = true;
      _loadFailed = false;
      _errorMessage = null;
    });

    final url = _currentUrl(server);

    if (PlatformUtils.isWindows) {
      if (_winReady && _winController != null) {
        _fallback.start(server, fresh: fresh);
        try {
          await _winController!.loadUrl(url);
        } catch (e) {
          if (mounted) _fallback.failed();
        }
      } else {
        setState(() => _isLoading = false);
      }
    } else if (PlatformUtils.isMacOS) {
      _fallback.start(server, fresh: fresh);
      await _macController?.loadRequest(Uri.parse(url));
    } else {
      setState(() => _isLoading = false);
    }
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
    _loadUrl(next, fresh: false);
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

  void _setFullScreen(bool fullScreen) {
    if (fullScreen == _isFullScreen) return;
    _isFullScreen = fullScreen;
    _cursorHidden = false;
    _restartCursorTimer();
    if (mounted) setState(() {});
    _windowChannel
        .invokeMethod<void>('setFullScreen', fullScreen)
        .catchError((Object e) => debugPrint('setFullScreen failed: $e'));
  }

  /// Shows the cursor again, then hides it once the mouse stays still.
  /// Only runs in fullscreen; outside it the cursor always shows.
  void _restartCursorTimer() {
    _cursorIdleTimer?.cancel();
    if (!_isFullScreen) return;
    _cursorIdleTimer = Timer(_cursorIdleDelay, () {
      if (mounted && _isFullScreen) setState(() => _cursorHidden = true);
    });
  }

  void _onMouseMove(PointerEvent _) {
    if (_cursorHidden) setState(() => _cursorHidden = false);
    _restartCursorTimer();
  }

  /// Escape leaves fullscreen first; a second press leaves the player.
  void _onEscape() {
    if (_isFullScreen) {
      _winController
          ?.executeScript('document.exitFullscreen()')
          .catchError((_) {});
      _setFullScreen(false);
    } else {
      Navigator.maybePop(context);
    }
  }

  void _switchServer(StreamServer server) {
    server.savePreferred();
    _loadUrl(server);
  }

  void _changeEpisode(int delta) {
    if (widget.isMovie) return;
    final nextEp = _episode + delta;
    if (nextEp < 1) return;
    _beginNewVideo();
    setState(() => _episode = nextEp);
    _saveProgress();
    if (_server != null) _loadUrl(_server!);
  }

  Future<void> _openInExternalBrowser() async {
    final server = _server ?? StreamServer.values.first;
    final uri = Uri.parse(_currentUrl(server));
    await launchUrl(uri, mode: LaunchMode.externalApplication);
    // No playback reports come back from the browser, so launching it is
    // the only sign this episode and server are being watched.
    final item = widget.mediaItem;
    if (item == null) return;
    WatchHistoryService().addToHistory(
      item,
      season: _season,
      episode: _episode,
      server: server.name,
      takeOver: true,
    );
  }

  /// Starts the next episode from the top. The episode being left keeps its
  /// saved position until the new one has played a while.
  void _beginNewVideo() {
    _progress.resetForNewVideo();
    _startAt = 0;
    _winController
        ?.executeScript(PlaybackProgress.cancelStartAt)
        .catchError((_) {});
    _macController
        ?.runJavaScript(PlaybackProgress.cancelStartAt)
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

  void _handleUrlChanged(String rawUrl) {
    if (widget.isMovie) return;
    final uri = Uri.tryParse(rawUrl);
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

    _beginNewVideo();
    if (mounted) {
      setState(() {
        _season = season;
        _episode = episode;
      });
    }
    _saveProgress();
    // The player moved on by itself: check the new episode plays too.
    final server = _server;
    if (server != null && _embedded) _fallback.start(server);
  }

  @override
  void dispose() {
    _winLoadingSub?.cancel();
    _winUrlSub?.cancel();
    _winFullScreenSub?.cancel();
    _winMessageSub?.cancel();
    _cursorIdleTimer?.cancel();
    _fallback.dispose();
    _progress.dispose();
    if (_isFullScreen) {
      _windowChannel
          .invokeMethod<void>('setFullScreen', false)
          .catchError((_) {});
    }
    if (_winInitStarted && _winController != null) {
      _winController!.dispose().catchError((_) {});
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.mediaItem?.title ?? 'Now Playing';

    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _onEscape},
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: Column(
            children: [
              // ===== DESKTOP PLAYER TOP BAR =====
              // Hidden in fullscreen so the video takes the whole screen.
              if (!_isFullScreen)
                Container(
                  height: 58,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF12121A),
                    border: Border(
                      bottom: BorderSide(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      // Back button
                      TextButton.icon(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.arrow_back_rounded, size: 19),
                        label: const Text('Back'),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                      ),

                      const SizedBox(width: 12),
                      Container(
                        width: 1,
                        height: 22,
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                      const SizedBox(width: 16),

                      // Title + Episode badge
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (!widget.isMovie) ...[
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryAccent.withValues(
                                    alpha: 0.2,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: AppTheme.primaryAccent.withValues(
                                      alpha: 0.45,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  'S$_season • E$_episode',
                                  style: const TextStyle(
                                    color: AppTheme.primaryAccent,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      // Prev / Next Episode controls for TV shows
                      if (!widget.isMovie) ...[
                        IconButton(
                          tooltip: 'Previous Episode',
                          onPressed: _episode > 1
                              ? () => _changeEpisode(-1)
                              : null,
                          icon: const Icon(Icons.skip_previous_rounded),
                          color: Colors.white,
                        ),
                        IconButton(
                          tooltip: 'Next Episode',
                          onPressed: () => _changeEpisode(1),
                          icon: const Icon(Icons.skip_next_rounded),
                          color: Colors.white,
                        ),
                        const SizedBox(width: 8),
                      ],

                      // Server Switcher Pills
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: AppTheme.backgroundSecondary,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final server in StreamServer.values)
                              MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: GestureDetector(
                                  onTap: () => _switchServer(server),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 150),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _server == server
                                          ? AppTheme.primaryAccent
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                    child: Text(
                                      server.label,
                                      style: TextStyle(
                                        color: _server == server
                                            ? Colors.white
                                            : AppTheme.textSecondary,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),

                      const SizedBox(width: 10),

                      // Reload button
                      if (PlatformUtils.isWindows || PlatformUtils.isMacOS)
                        IconButton(
                          tooltip: 'Reload Stream',
                          onPressed: _server != null
                              ? () => _loadUrl(_server!)
                              : null,
                          icon: const Icon(
                            Icons.refresh_rounded,
                            color: Colors.white70,
                            size: 20,
                          ),
                        ),

                      // Open in external browser
                      Tooltip(
                        message: 'Open in External Browser',
                        child: OutlinedButton.icon(
                          onPressed: _openInExternalBrowser,
                          icon: const Icon(Icons.open_in_new_rounded, size: 16),
                          label: const Text('Browser'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              // ===== VIDEO STAGE =====
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _buildPlayerStage(),
                    if (_isLoading) const PlayerShimmer(),
                    // Clear layer over the video: hides the cursor when idle
                    // in fullscreen. Translucent, so clicks reach the player.
                    if (_isFullScreen)
                      Positioned.fill(
                        child: MouseRegion(
                          opaque: false,
                          hitTestBehavior: HitTestBehavior.translucent,
                          cursor: _cursorHidden
                              ? SystemMouseCursors.none
                              : MouseCursor.defer,
                          onHover: _onMouseMove,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlayerStage() {
    if (_loadFailed) {
      return _buildFallbackView(
        icon: Icons.cloud_off_rounded,
        heading: "${_server?.label ?? 'Stream'} couldn't load",
        subtitle:
            _errorMessage ??
            'Try switching servers above or launch the stream directly in your browser.',
      );
    }

    if (PlatformUtils.isWindows) {
      if (_winReady && _winController != null) {
        return win_wv.Webview(_winController!);
      }
      return const SizedBox.shrink();
    }

    if (PlatformUtils.isMacOS && _macController != null) {
      return WebViewWidget(controller: _macController!);
    }

    // Linux / Web browser fallback
    return _buildFallbackView(
      icon: Icons.ondemand_video_rounded,
      heading: 'Ready to Stream in Browser',
      subtitle:
          'Embedded WebView playback is supported on Windows and macOS. Launch the stream directly in your browser using your selected server (${_server?.label ?? 'VidLink'}).',
    );
  }

  Widget _buildFallbackView({
    required IconData icon,
    required String heading,
    required String subtitle,
  }) {
    final others = StreamServer.values.where((s) => s != _server);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: AppTheme.backgroundSecondary,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: AppTheme.primaryAccent, size: 54),
              const SizedBox(height: 16),
              Text(
                heading,
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                subtitle,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(height: 1.5),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  ElevatedButton.icon(
                    onPressed: _openInExternalBrowser,
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text('Open in Browser'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 14,
                      ),
                    ),
                  ),
                  if (PlatformUtils.isWindows || PlatformUtils.isMacOS) ...[
                    for (final server in others)
                      OutlinedButton(
                        onPressed: () => _switchServer(server),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 14,
                          ),
                        ),
                        child: Text('Try ${server.label}'),
                      ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
