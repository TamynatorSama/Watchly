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

    test('resets the position for a different episode', () async {
      final service = WatchHistoryService();
      await service.addToHistory(
        _show,
        season: 2,
        episode: 3,
        positionSeconds: 600,
      );
      await service.addToHistory(_show, season: 2, episode: 4);

      final entry = await service.getHistoryEntry(7, isMovie: false);
      expect(entry!.positionSeconds, 0);
    });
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
