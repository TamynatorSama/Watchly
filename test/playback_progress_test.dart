import 'package:flutter_test/flutter_test.dart';
import 'package:movie_streaming_app/models/media_item.dart';
import 'package:movie_streaming_app/models/watch_history_item.dart';
import 'package:movie_streaming_app/services/playback_progress.dart';
import 'package:movie_streaming_app/services/stream_server.dart';
import 'package:movie_streaming_app/services/supabase_service.dart';
import 'package:movie_streaming_app/services/watch_history_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _show = MediaItem(
  id: 7,
  title: 'Show',
  overview: '',
  posterPath: '',
  backdropPath: '',
  voteAverage: 8,
  releaseDate: '2020-01-01',
  isMovie: false,
);

WatchHistoryItem _entry({
  bool isMovie = false,
  int season = 2,
  int episode = 3,
  int position = 600,
  int duration = 2400,
}) => WatchHistoryItem(
  tmdbId: 7,
  title: 'Show',
  voteAverage: 8,
  releaseDate: '2020-01-01',
  isMovie: isMovie,
  season: season,
  episode: episode,
  positionSeconds: position,
  durationSeconds: duration,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SupabaseService.setTestAuthState(AuthSnapshot.guest);
  });

  group('WatchHistoryItem.resumePositionFor', () {
    test('resumes the same episode at the saved second', () {
      expect(_entry().resumePositionFor(season: 2, episode: 3), 600);
    });

    test('starts other episodes from the top', () {
      expect(_entry().resumePositionFor(season: 2, episode: 4), isNull);
    });

    test('ignores barely-started and practically finished videos', () {
      expect(
        _entry(position: 5).resumePositionFor(season: 2, episode: 3),
        isNull,
      );
      expect(
        _entry(position: 2350).resumePositionFor(season: 2, episode: 3),
        isNull,
      );
    });

    test('movies ignore season and episode', () {
      expect(_entry(isMovie: true).resumePositionFor(), 600);
    });
  });

  test('position survives local JSON and Supabase row round trips', () {
    final item = _entry(position: 1234, duration: 5400);
    final fromJson = WatchHistoryItem.fromJson(item.toJson());
    final fromRow = WatchHistoryItem.fromSupabaseRow(item.toSupabaseRow('u'));
    for (final copy in [fromJson, fromRow]) {
      expect(copy.positionSeconds, 1234);
      expect(copy.durationSeconds, 5400);
    }
    // Rows from before the columns existed still load.
    final oldRow = item.toSupabaseRow('u')
      ..remove('position_seconds')
      ..remove('duration_seconds');
    expect(WatchHistoryItem.fromSupabaseRow(oldRow).positionSeconds, 0);
  });

  group('WatchHistoryService.addToHistory', () {
    test(
      'keeps the saved position when the same episode is reopened',
      () async {
        final service = WatchHistoryService();
        await service.addToHistory(
          _show,
          season: 2,
          episode: 3,
          positionSeconds: 600,
          durationSeconds: 2400,
        );
        await service.addToHistory(_show, season: 2, episode: 3);

        final entry = await service.getHistoryEntry(7, isMovie: false);
        expect(entry!.positionSeconds, 600);
        expect(entry.durationSeconds, 2400);
      },
    );

    test('skipping to another episode keeps the saved one', () async {
      final service = WatchHistoryService();
      await service.addToHistory(
        _show,
        season: 2,
        episode: 3,
        positionSeconds: 600,
        durationSeconds: 2400,
      );
      await service.addToHistory(_show, season: 2, episode: 4);
      await service.addToHistory(
        _show,
        season: 2,
        episode: 4,
        positionSeconds: 12,
      );

      final entry = await service.getHistoryEntry(7, isMovie: false);
      expect(entry!.episode, 3);
      expect(entry.resumePositionFor(season: 2, episode: 3), 600);
    });

    test('another episode takes over after 30s, keeping the old one as '
        'previous', () async {
      final service = WatchHistoryService();
      await service.addToHistory(
        _show,
        season: 2,
        episode: 3,
        positionSeconds: 600,
        durationSeconds: 2400,
        server: 'vidy',
      );
      await service.addToHistory(
        _show,
        season: 2,
        episode: 4,
        positionSeconds: 30,
        durationSeconds: 2500,
      );

      final entry = await service.getHistoryEntry(7, isMovie: false);
      expect(entry!.episode, 4);
      expect(entry.positionSeconds, 30);
      expect(entry.server, 'vidy');
      expect(entry.resumePositionFor(season: 2, episode: 3), 600);

      // Going back: episode 3 takes over again, episode 4 becomes previous.
      await service.addToHistory(
        _show,
        season: 2,
        episode: 3,
        positionSeconds: 640,
        server: 'vidLink',
      );
      final back = await service.getHistoryEntry(7, isMovie: false);
      expect(back!.episode, 3);
      expect(back.server, 'vidLink');
      expect(back.prevEpisode, 4);
      expect(back.prevPositionSeconds, 30);
    });

    test('takeOver moves the row without a position', () async {
      final service = WatchHistoryService();
      await service.addToHistory(_show, season: 2, episode: 3);
      await service.addToHistory(_show, season: 2, episode: 4, takeOver: true);
      final entry = await service.getHistoryEntry(7, isMovie: false);
      expect(entry!.episode, 4);
    });
  });

  test('server and previous episode survive JSON and Supabase round trips', () {
    final item = WatchHistoryItem(
      tmdbId: 7,
      title: 'Show',
      voteAverage: 8,
      releaseDate: '2020-01-01',
      isMovie: false,
      season: 2,
      episode: 4,
      server: 'vidy',
      prevSeason: 2,
      prevEpisode: 3,
      prevPositionSeconds: 600,
      prevDurationSeconds: 2400,
    );
    for (final copy in [
      WatchHistoryItem.fromJson(item.toJson()),
      WatchHistoryItem.fromSupabaseRow(item.toSupabaseRow('u')),
    ]) {
      expect(copy.server, 'vidy');
      expect(copy.resumePositionFor(season: 2, episode: 3), 600);
    }
  });

  group('PlaybackReport.parse', () {
    test('reads JSON strings and maps', () {
      final a = PlaybackReport.parse('{"t":61.7,"d":3600.2,"r":"pause"}')!;
      expect(a.positionSeconds, 61);
      expect(a.durationSeconds, 3600);
      expect(a.reason, 'pause');
      expect(PlaybackReport.parse({'t': 10, 'd': 0})!.reason, 'tick');
    });

    test('rejects malformed or absurd values', () {
      expect(PlaybackReport.parse('not json'), isNull);
      expect(PlaybackReport.parse({'t': 0}), isNull);
      expect(PlaybackReport.parse({'t': 'x'}), isNull);
      expect(PlaybackReport.parse({'t': 999999}), isNull);
    });
  });

  test('tracker drops reports from the episode it left', () async {
    var episode = 2;
    var readies = 0;
    final tracker = PlaybackProgressTracker(
      item: _show,
      season: () => 1,
      episode: () => episode,
      server: () => 'vidy',
      onReady: () => readies++,
    );
    tracker.handleMessage('{"t":0,"r":"ready","p":"/tv/7/1/2"}');
    tracker.handleMessage('{"t":95,"d":1800,"r":"pause","p":"/tv/7/1/2"}');
    episode = 3;
    tracker.resetForNewVideo();
    // Episode 2's page unloading after the switch.
    tracker.handleMessage('{"t":1790,"d":1800,"r":"pause","p":"/tv/7/1/2"}');
    tracker.handleMessage('{"t":0,"r":"ready","p":"/tv/7/1/2"}');
    expect(tracker.positionSeconds, 0);
    expect(readies, 1);
    tracker.handleMessage('{"t":0,"r":"ready","p":"/tv/7/1/3"}');
    expect(readies, 2);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    tracker.dispose();

    final entry = await WatchHistoryService().getHistoryEntry(
      7,
      isMovie: false,
    );
    expect(entry!.episode, 2);
    expect(entry.positionSeconds, 95);
    expect(entry.server, 'vidy');
  });

  group('ServerFallback', () {
    const timeout = Duration(milliseconds: 30);
    Future<void> wait() =>
        Future<void>.delayed(const Duration(milliseconds: 60));

    test('tries the other server once, then gives up', () async {
      final tried = <StreamServer>[];
      var gaveUp = false;
      late ServerFallback fallback;
      fallback = ServerFallback(
        timeout: timeout,
        onTryNext: (s) {
          tried.add(s);
          fallback.start(s, fresh: false);
        },
        onAllFailed: () => gaveUp = true,
      );
      fallback.start(StreamServer.vidLink);
      await wait();
      expect(tried, [StreamServer.vidy]);
      await wait();
      expect(gaveUp, isTrue);
      expect(tried, [StreamServer.vidy]);
      fallback.dispose();
    });

    test('a ready video stops the timer', () async {
      var moved = false;
      final fallback = ServerFallback(
        timeout: timeout,
        onTryNext: (_) => moved = true,
        onAllFailed: () => moved = true,
      )..start(StreamServer.vidLink);
      fallback.ready();
      await wait();
      expect(moved, isFalse);
    });
  });

  test('tracker saves reported position into history', () async {
    final tracker = PlaybackProgressTracker(
      item: _show,
      season: () => 1,
      episode: () => 2,
    );
    tracker.handleMessage('{"t":95,"d":1800,"r":"pause"}');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    tracker.dispose();

    final entry = await WatchHistoryService().getHistoryEntry(
      7,
      isMovie: false,
    );
    expect(entry!.resumePositionFor(season: 1, episode: 2), 95);
  });

  test('VidLink URL carries startAt only when resuming', () {
    final resume = StreamServer.vidLink.url(
      tmdbId: 1,
      isMovie: true,
      startAtSeconds: 300,
    );
    expect(Uri.parse(resume).queryParameters['startAt'], '300');
    final fresh = StreamServer.vidLink.url(tmdbId: 1, isMovie: true);
    expect(fresh.contains('startAt'), isFalse);
  });
}
