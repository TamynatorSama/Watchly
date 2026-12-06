import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'core/platform_utils.dart';
import 'core/theme.dart';
import 'pc/pc_navigation.dart';
import 'services/app_settings_service.dart';
import 'services/profile_service.dart';
import 'services/supabase_service.dart';
import 'widgets/main_navigation.dart';

final RouteObserver<ModalRoute<void>> routeObserver =
    RouteObserver<ModalRoute<void>>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Lock orientation to portrait on mobile only; let desktop/web resize freely.
  if (!PlatformUtils.isDesktopOS && !kIsWeb) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  await dotenv.load(fileName: ".env");
  await Future.wait([
    AppSettingsService().loadSettings(),
    ProfileService().loadProfile(),
  ]);
  await SupabaseService.initialize();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Watchly',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      navigatorObservers: [routeObserver],
      home: Builder(
        builder: (context) => PlatformUtils.isPc(context)
            ? const PcNavigation()
            : const MainNavigation(),
      ),
    );
  }
}
