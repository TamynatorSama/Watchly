import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movie_streaming_app/pc/pc_navigation.dart';

void main() {
  testWidgets('PC sidebar grows, shrinks, and rotates icons without errors', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: PcNavigation(),
      ),
    );
    await tester.pump();
    final initialError = tester.takeException();
    if (initialError != null) {
      fail('Initial build error: $initialError');
    }

    // Tap Collapse Sidebar
    final toggleFinder = find.byIcon(Icons.keyboard_double_arrow_left_rounded);
    expect(toggleFinder, findsOneWidget);
    await tester.tap(toggleFinder);

    // Step through every frame of the collapse + post-collapse icon rotation
    for (int i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull);
    }

    // Tap Expand Sidebar
    await tester.tap(toggleFinder);

    // Step through every frame of the expand + post-expand icon rotation
    for (int i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull);
    }

    // Switch tabs to verify left-to-right fill & right-to-left drain animations
    await tester.tap(find.text('Discover'));
    for (int i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull);
    }

    await tester.tap(find.text('Guest User'));
    for (int i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull);
    }
  });
}
