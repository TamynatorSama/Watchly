import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Platform helpers for selecting PC-first vs mobile layouts.
///
/// Uses [defaultTargetPlatform] and [kIsWeb] instead of `dart:io` so this file
/// stays safe to import on Web as well as Android, iOS, Windows, macOS, and Linux.
class PlatformUtils {
  /// Minimum viewport width on Web to treat the browser as a PC.
  static const double pcWebBreakpoint = 900.0;

  /// True when running natively on Windows, macOS, or Linux.
  static bool get isDesktopOS {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux;
  }

  /// True when running natively on Windows.
  static bool get isWindows =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  /// True when running natively on macOS.
  static bool get isMacOS =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

  /// True when running on a desktop OS (Windows, macOS, Linux) OR on Web
  /// with a viewport width of at least [pcWebBreakpoint].
  static bool isPc(BuildContext context) {
    if (isDesktopOS) return true;
    if (kIsWeb) {
      return MediaQuery.sizeOf(context).width >= pcWebBreakpoint;
    }
    return false;
  }
}
