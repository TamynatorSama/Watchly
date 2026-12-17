import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../models/media_item.dart';
import 'watch_history_service.dart';

/// Reads where the embedded player is in the video and resumes it there.
///
/// The players are third-party pages, so [script] is injected into them. It
/// reports `{"t": seconds, "d": duration, "r": reason, "p": pathname}` to
/// the app through
/// [channelName] (a `JavaScriptChannel` in webview_flutter) or
/// `chrome.webview.postMessage` (WebView2 on Windows), and seeks to
/// `window.__watchlyStartAt` once if the player didn't start there itself.
class PlaybackProgress {
  PlaybackProgress._();

  static const channelName = 'WatchlyProgress';

  /// Idempotent: safe to inject on every page event, like the ad guard.
  static const script = r'''
(function () {
  if (window.__watchlyProgress) return;
  window.__watchlyProgress = true;

  function post(o) {
    // The page path says which episode a report is about, so the app can
    // drop late reports from the episode it just left.
    o.p = location.pathname;
    var msg = JSON.stringify(o);
    try {
      if (window.WatchlyProgress) window.WatchlyProgress.postMessage(msg);
      else if (window.chrome && window.chrome.webview)
        window.chrome.webview.postMessage(msg);
    } catch (e) {}
  }

  // A video loaded: the server works, even before anything plays.
  // Once per episode: VidLink fires it on every player event.
  var readyPath = null;
  function ready() {
    if (readyPath === location.pathname) return;
    readyPath = location.pathname;
    post({ t: 0, d: 0, r: 'ready' });
  }

  var lastSent = 0;
  function send(t, d, reason) {
    if (!isFinite(t) || t <= 0) return;
    // Hold early ticks while a resume seek is pending, so they can't
    // overwrite the saved position with a few seconds.
    if (window.__watchlyStartAt > 0 && reason !== 'seek') return;
    var now = Date.now();
    if (reason === 'tick' && now - lastSent < 4000) return;
    lastSent = now;
    post({ t: t, d: isFinite(d) ? d : 0, r: reason });
  }

  function resume(v) {
    var at = window.__watchlyStartAt;
    if (!(at > 0) || !(v.readyState >= 1)) return;
    window.__watchlyStartAt = 0;
    // Player already honoured its own start parameter.
    if (Math.abs(v.currentTime - at) < 5) return;
    try { v.currentTime = at; } catch (e) {}
  }

  function hook(v) {
    if (v.__watchlyHooked) return;
    v.__watchlyHooked = true;
    v.addEventListener('loadedmetadata', function () { ready(); resume(v); });
    v.addEventListener('timeupdate', function () {
      // Also here: a player that moves to the next episode in-page may load
      // the video before the URL changes.
      ready();
      resume(v);
      send(v.currentTime, v.duration, 'tick');
    });
    ['pause', 'seeked', 'ended'].forEach(function (ev) {
      v.addEventListener(ev, function () {
        send(v.currentTime, v.duration, ev === 'seeked' ? 'seek' : ev);
      });
    });
    if (v.readyState >= 1) ready();
    resume(v);
  }

  function scan() {
    var vids = document.getElementsByTagName('video');
    for (var i = 0; i < vids.length; i++) hook(vids[i]);
  }
  scan();
  setInterval(scan, 2000);

  // VidLink also reports progress as PLAYER_EVENT messages.
  window.addEventListener('message', function (e) {
    var m = e.data;
    if (typeof m === 'string') { try { m = JSON.parse(m); } catch (_) { return; } }
    if (!m || m.type !== 'PLAYER_EVENT' || !m.data) return;
    var d = m.data;
    ready();
    if (typeof d.currentTime !== 'number') return;
    var ev = d.event === 'timeupdate' ? 'tick' : String(d.event || 'tick');
    send(d.currentTime, d.duration, ev);
  });

  window.addEventListener('pagehide', function () {
    var vids = document.getElementsByTagName('video');
    for (var i = 0; i < vids.length; i++)
      send(vids[i].currentTime, vids[i].duration, 'pause');
  });
})();
''';

  /// Sets the resume point for [script], once per page: the scripts are
  /// re-injected on every load event and mustn't re-arm a finished seek.
  static String startAtScript(int seconds) =>
      'if (!window.__watchlyStartAtSet) { window.__watchlyStartAtSet = true; '
      'window.__watchlyStartAt = ${seconds > 0 ? seconds : 0}; }';

  /// Drops a resume seek that hasn't happened yet. Run when the player moves
  /// to another episode inside the same page, so the old episode's saved time
  /// can't be applied to the new one.
  static const cancelStartAt = 'window.__watchlyStartAt = 0;';

  /// What to inject on each page event: the resume point first, so the
  /// progress script holds back early ticks until it has seeked.
  static String injection(int startAtSeconds) =>
      '${startAtScript(startAtSeconds)}\n$script';
}

/// One playback-position report from the page.
@immutable
class PlaybackReport {
  final int positionSeconds;
  final int durationSeconds;

  /// tick, pause, seek, ended, ready, ...
  final String reason;

  /// Path of the page that sent it, e.g. `/tv/1399/1/2`, or null.
  final String? path;

  const PlaybackReport(
    this.positionSeconds,
    this.durationSeconds,
    this.reason, {
    this.path,
  });

  /// A video loaded on the page; carries no position.
  bool get isReady => reason == 'ready';

  /// Season and episode from a `/tv/{id}/{season}/{episode}` [path], or
  /// null for movies and paths in another shape.
  ({int tmdbId, int season, int episode})? get tvEpisode {
    final segments = Uri.tryParse(path ?? '')?.pathSegments ?? const [];
    if (segments.length < 4 || segments[0] != 'tv') return null;
    final id = int.tryParse(segments[1]);
    final season = int.tryParse(segments[2]);
    final episode = int.tryParse(segments[3]);
    if (id == null || season == null || episode == null) return null;
    return (tmdbId: id, season: season, episode: episode);
  }

  /// Parses a message from the page, which may arrive as a JSON string or as
  /// an already-decoded map. Returns null for anything malformed.
  static PlaybackReport? parse(Object? message) {
    Object? data = message;
    if (data is String) {
      try {
        data = jsonDecode(data);
      } catch (_) {
        return null;
      }
    }
    if (data is! Map) return null;
    final t = data['t'];
    final d = data['d'];
    final reason = '${data['r'] ?? 'tick'}';
    final p = data['p'];
    final path = p is String ? p : null;
    if (reason == 'ready') return PlaybackReport(0, 0, reason, path: path);
    if (t is! num || !t.isFinite || t <= 0) return null;
    final duration = d is num && d.isFinite && d > 0 ? d.round() : 0;
    // The page is third-party: ignore absurd values (over 24 hours).
    if (t > 86400 || duration > 86400) return null;
    return PlaybackReport(t.floor(), duration, reason, path: path);
  }
}

/// Saves playback position as the page reports it: locally every report,
/// to Supabase at most every [cloudInterval] and whenever playback pauses,
/// ends, the app goes to the background, or the player closes.
class PlaybackProgressTracker with WidgetsBindingObserver {
  PlaybackProgressTracker({
    required this.item,
    required this.season,
    required this.episode,
    this.server,
    this.onReady,
    this.cloudInterval = const Duration(seconds: 30),
    WatchHistoryService? historyService,
  }) : _history = historyService ?? WatchHistoryService() {
    WidgetsBinding.instance.addObserver(this);
  }

  final MediaItem? item;

  /// Current season/episode, read at save time since the player can move on.
  final int Function() season;
  final int Function() episode;

  /// [StreamServer.name] of the server playing, saved with the position.
  final String? Function()? server;

  /// Called when the page reports that a video loaded for the current
  /// episode.
  final VoidCallback? onReady;

  final Duration cloudInterval;
  final WatchHistoryService _history;

  int _position = 0;
  int _duration = 0;
  bool _dirty = false;
  DateTime _lastCloudPush = DateTime.fromMillisecondsSinceEpoch(0);

  /// Last position the page reported for the current video.
  int get positionSeconds => _position;

  /// Call when the player moves to another episode.
  void resetForNewVideo() {
    _position = 0;
    _duration = 0;
    _dirty = false;
  }

  void handleMessage(Object? message) {
    final report = PlaybackReport.parse(message);
    if (report == null || !_isForCurrentEpisode(report)) return;
    if (report.isReady) {
      onReady?.call();
      return;
    }
    if (item == null) return;
    _position = report.positionSeconds;
    if (report.durationSeconds > 0) _duration = report.durationSeconds;
    _dirty = true;

    final now = DateTime.now();
    final pushCloud =
        report.reason != 'tick' ||
        now.difference(_lastCloudPush) >= cloudInterval;
    if (pushCloud) _lastCloudPush = now;
    _save(syncToCloud: pushCloud);
  }

  /// False for reports from a page showing another episode, such as the one
  /// the player just left, still sending as it unloads.
  bool _isForCurrentEpisode(PlaybackReport report) {
    final media = item;
    final ep = report.tvEpisode;
    if (media == null || media.isMovie || ep == null) return true;
    if (ep.tmdbId != media.id) return true;
    return ep.season == season() && ep.episode == episode();
  }

  /// Pushes the latest unsynced position everywhere.
  void flush() {
    if (!_dirty || item == null) return;
    _lastCloudPush = DateTime.now();
    _save(syncToCloud: true);
  }

  void _save({required bool syncToCloud}) {
    final media = item;
    if (media == null) return;
    if (syncToCloud) _dirty = false;
    unawaited(
      _history
          .addToHistory(
            media,
            season: season(),
            episode: episode(),
            positionSeconds: _position,
            durationSeconds: _duration,
            server: server?.call(),
            syncToCloud: syncToCloud,
          )
          .catchError((Object e) => debugPrint('Saving position failed: $e')),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      flush();
    }
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    flush();
  }
}
