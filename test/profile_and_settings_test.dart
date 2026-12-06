import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movie_streaming_app/models/local_profile.dart';
import 'package:movie_streaming_app/models/media_item.dart';
import 'package:movie_streaming_app/pc/screens/pc_profile_screen.dart';
import 'package:movie_streaming_app/screens/app_settings_screen.dart';
import 'package:movie_streaming_app/screens/edit_profile_screen.dart';
import 'package:movie_streaming_app/screens/help_support_screen.dart';
import 'package:movie_streaming_app/screens/profile_screen.dart';
import 'package:movie_streaming_app/services/app_settings_service.dart';
import 'package:movie_streaming_app/services/profile_service.dart';
import 'package:movie_streaming_app/services/supabase_service.dart';
import 'package:movie_streaming_app/services/watch_history_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ProfileService.notifier.value = LocalProfile.defaults;
    SupabaseService.setTestAuthState(AuthSnapshot.guest);
  });

  testWidgets(
    'ProfileScreen shows online sync banner and omits Notifications',
    (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
      await tester.pumpAndSettle();

      expect(
        find.text('Online Version • Cloud Sync Available'),
        findsOneWidget,
      );
      expect(find.text('Notifications'), findsNothing);
      expect(find.text('Sign In / Create Account'), findsOneWidget);
      expect(find.text('Edit Profile'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('App Settings'), 150);
      expect(find.text('App Settings'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Help & Support'), 150);
      expect(find.text('Help & Support'), findsOneWidget);
    },
  );

  testWidgets(
    'EditProfileScreen saves name and avatar locally and updates ProfileScreen',
    (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Edit Profile'));
      await tester.pumpAndSettle();

      expect(find.byType(EditProfileScreen), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Alex Rivera');
      await tester.pump();

      await tester.ensureVisible(find.text('Sci-Fi'));
      await tester.tap(find.text('Sci-Fi'));
      await tester.pump();

      await tester.ensureVisible(find.text('Save Changes'));
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(find.text('Alex Rivera'), findsOneWidget);

      // Reload from SharedPreferences to verify persistence
      final loaded = await ProfileService().loadProfile();
      expect(loaded.name, 'Alex Rivera');
      expect(loaded.avatarId, 'rocket');
    },
  );

  testWidgets(
    'AppSettingsScreen shows online sync section and persists toggles',
    (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: AppSettingsScreen()));
      await tester.pumpAndSettle();

      expect(
        find.text('Online Version • Cloud Sync Available'),
        findsOneWidget,
      );
      expect(find.text('Online Account & Cloud Sync'), findsOneWidget);
      expect(find.text('Default Stream Server'), findsOneWidget);

      await tester.ensureVisible(find.text('Data Saver Mode'));
      await tester.tap(find.text('Data Saver Mode'));
      await tester.pumpAndSettle();

      final saved = await AppSettingsService().loadSettings();
      expect(saved.dataSaver, isTrue);
    },
  );

  testWidgets('HelpSupportScreen shows online sync info and expandable FAQs', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HelpSupportScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Seamless Cloud Sync & Guest Mode'), findsOneWidget);
    expect(find.text('Mobile & PC Sync'), findsOneWidget);
    expect(find.text('Optional Guest Mode'), findsOneWidget);

    await tester.tap(
      find.text('What happens to my local watch history when I log in?'),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('automatically merges'), findsOneWidget);
  });

  testWidgets(
    'PcProfileScreen shows online sync banner and omits Notifications',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: PcProfileScreen())),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Online Version • Cloud Sync Available'),
        findsOneWidget,
      );
      expect(find.text('Notifications'), findsNothing);
      expect(find.text('Edit Profile'), findsOneWidget);
      expect(find.text('App Settings'), findsOneWidget);
      expect(find.text('Help & Support'), findsOneWidget);
    },
  );

  testWidgets(
    'PcProfileScreen asks for confirmation before clearing watch history',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final historyService = WatchHistoryService();
      await historyService.addToHistory(
        MediaItem(
          id: 42,
          title: 'Inception',
          overview: 'Dream heist',
          posterPath: '',
          backdropPath: '',
          voteAverage: 8.8,
          releaseDate: '2010-07-16',
          isMovie: true,
        ),
      );

      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: PcProfileScreen())),
      );
      await tester.pumpAndSettle();

      expect(find.text('Remove all 1 watched item'), findsOneWidget);

      // Tap Clear Watch History -> confirmation dialog appears
      await tester.tap(find.text('Clear Watch History'));
      await tester.pumpAndSettle();

      expect(find.text('Clear Watch History?'), findsOneWidget);

      // Cancel keeps history intact
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect((await historyService.getWatchHistory()).length, 1);

      // Confirm clears history
      await tester.tap(find.text('Clear Watch History'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear History'));
      await tester.pumpAndSettle();

      expect(await historyService.getWatchHistory(), isEmpty);
      expect(find.text('Remove all 0 watched items'), findsOneWidget);
    },
  );
}
