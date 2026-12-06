import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movie_streaming_app/models/watch_history_item.dart';
import 'package:movie_streaming_app/screens/auth_screen.dart';
import 'package:movie_streaming_app/screens/edit_profile_screen.dart';
import 'package:movie_streaming_app/services/stream_server.dart';
import 'package:movie_streaming_app/services/supabase_service.dart';
import 'package:movie_streaming_app/services/watch_history_service.dart';
import 'package:movie_streaming_app/widgets/online_sync_banner.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SupabaseService.setTestAuthState(AuthSnapshot.guest);
  });

  group('WatchHistoryService.mergeHistories', () {
    test(
      'pushes local-only guest history up and pulls remote-only history down',
      () {
        final t1 = DateTime.utc(2026, 12, 1, 10, 0);
        final t2 = DateTime.utc(2026, 12, 2, 15, 0);

        final localOnly = WatchHistoryItem(
          tmdbId: 101,
          title: 'Local Movie',
          voteAverage: 8.1,
          releaseDate: '2024-01-01',
          isMovie: true,
          lastWatched: t2,
        );
        final remoteOnly = WatchHistoryItem(
          tmdbId: 202,
          title: 'PC Show',
          voteAverage: 8.9,
          releaseDate: '2023-05-10',
          isMovie: false,
          season: 2,
          episode: 4,
          lastWatched: t1,
        );

        final result = WatchHistoryService.mergeHistories(
          local: [localOnly],
          remote: [remoteOnly],
        );

        expect(result.merged.map((e) => e.tmdbId).toList(), [101, 202]);
        expect(result.toUpload.map((e) => e.tmdbId).toList(), [101]);
      },
    );

    test('resolves conflicts by keeping the newest lastWatched timestamp', () {
      final older = DateTime.utc(2026, 12, 1, 10, 0);
      final newer = DateTime.utc(2026, 12, 3, 18, 30);

      final localNewer = WatchHistoryItem(
        tmdbId: 500,
        title: 'Series A',
        voteAverage: 8.5,
        releaseDate: '2022-01-01',
        isMovie: false,
        season: 1,
        episode: 6,
        lastWatched: newer,
      );
      final remoteOlder = WatchHistoryItem(
        tmdbId: 500,
        title: 'Series A',
        voteAverage: 8.5,
        releaseDate: '2022-01-01',
        isMovie: false,
        season: 1,
        episode: 3,
        lastWatched: older,
      );

      final localOlder = WatchHistoryItem(
        tmdbId: 600,
        title: 'Series B',
        voteAverage: 7.9,
        releaseDate: '2021-01-01',
        isMovie: false,
        season: 1,
        episode: 2,
        lastWatched: older,
      );
      final remoteNewer = WatchHistoryItem(
        tmdbId: 600,
        title: 'Series B',
        voteAverage: 7.9,
        releaseDate: '2021-01-01',
        isMovie: false,
        season: 2,
        episode: 1,
        lastWatched: newer,
      );

      final result = WatchHistoryService.mergeHistories(
        local: [localNewer, localOlder],
        remote: [remoteOlder, remoteNewer],
      );

      final mergedA = result.merged.firstWhere((e) => e.tmdbId == 500);
      final mergedB = result.merged.firstWhere((e) => e.tmdbId == 600);

      expect(mergedA.episode, 6);
      expect(mergedB.season, 2);
      expect(mergedB.episode, 1);

      // Only the item where local was newer should be uploaded to Supabase.
      expect(result.toUpload.map((e) => e.tmdbId).toList(), [500]);
    });

    test('WatchHistoryItem round-trips cleanly to and from Supabase row', () {
      final original = WatchHistoryItem(
        tmdbId: 777,
        title: 'Interstellar',
        posterPath: '/poster.jpg',
        backdropPath: '/backdrop.jpg',
        voteAverage: 8.6,
        releaseDate: '2014-11-05',
        isMovie: true,
        season: 1,
        episode: 1,
        lastWatched: DateTime.utc(2026, 12, 5, 12, 0),
      );

      final row = original.toSupabaseRow('user-123');
      expect(row['user_id'], 'user-123');
      expect(row['tmdb_id'], 777);

      final decoded = WatchHistoryItem.fromSupabaseRow(row);
      expect(decoded.tmdbId, original.tmdbId);
      expect(decoded.title, original.title);
      expect(decoded.posterPath, original.posterPath);
      expect(decoded.isMovie, original.isMovie);
      expect(decoded.lastWatched.toUtc(), original.lastWatched.toUtc());
    });
  });

  testWidgets('AuthScreen supports switching between Sign In and Sign Up', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AuthScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Sync Watchly Across Devices'), findsOneWidget);
    expect(find.text('Continue as Guest (Local History Only)'), findsOneWidget);

    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();

    expect(find.text('Display Name (optional)'), findsOneWidget);
    expect(find.text('Create Account'), findsWidgets);
  });

  testWidgets('OnlineSyncBanner reflects guest vs signed-in cloud sync state', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: OnlineSyncBanner())),
    );
    await tester.pumpAndSettle();

    expect(find.text('Online Version • Cloud Sync Available'), findsOneWidget);
    expect(find.text('Sign In / Sign Up'), findsOneWidget);

    SupabaseService.setTestAuthState(
      const AuthSnapshot(
        isConfigured: true,
        isSignedIn: true,
        userId: 'u1',
        email: 'alex@watchly.app',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Online Cloud Sync Active'), findsOneWidget);
    expect(find.textContaining('alex@watchly.app'), findsOneWidget);
    expect(find.text('Sync Now'), findsOneWidget);

    SupabaseService.setTestAuthState(
      AuthSnapshot(
        isConfigured: true,
        isSignedIn: true,
        userId: 'u1',
        email: 'alex@watchly.app',
        lastSyncedAt: DateTime.now(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Synced just now'), findsOneWidget);

    SupabaseService.setTestAuthState(
      const AuthSnapshot(
        isConfigured: true,
        isSignedIn: true,
        userId: 'u1',
        email: 'alex@watchly.app',
        lastSyncError: 'Sync failed. Check your connection and try again.',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cloud Sync Needs Attention'), findsOneWidget);
    expect(find.text('Retry Sync'), findsOneWidget);
  });

  testWidgets('EditProfileScreen shows cloud-aware banner when signed in', (
    WidgetTester tester,
  ) async {
    SupabaseService.setTestAuthState(
      const AuthSnapshot(
        isConfigured: true,
        isSignedIn: true,
        userId: 'u1',
        email: 'alex@watchly.app',
      ),
    );

    await tester.pumpWidget(const MaterialApp(home: EditProfileScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Account & Device Profile'), findsOneWidget);
  });

  test('StreamServer.url respects autoPlayNext setting for TV episodes', () {
    final enabledUrl = StreamServer.vidy.url(
      tmdbId: 1399,
      isMovie: false,
      season: 2,
      episode: 5,
      autoPlayNext: true,
    );
    final disabledUrl = StreamServer.vidy.url(
      tmdbId: 1399,
      isMovie: false,
      season: 2,
      episode: 5,
      autoPlayNext: false,
    );

    expect(enabledUrl, contains('autoplayNextEpisode=true'));
    expect(disabledUrl, contains('autoplayNextEpisode=false'));
  });
}
