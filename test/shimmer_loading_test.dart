import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movie_streaming_app/widgets/shimmer_loading.dart';

void main() {
  testWidgets('All app-wide shimmer skeletons render and animate cleanly', (
    WidgetTester tester,
  ) async {
    final widgets = <Widget>[
      const HomeShimmer(),
      const PcHomeShimmer(),
      const PosterGridShimmer(crossAxisCount: 3),
      const PosterGridShimmer(maxCrossAxisExtent: 205, showLabels: true),
      const DetailsSectionShimmer(),
      const DetailsSectionShimmer(compact: true),
      const EpisodesShimmer(),
      const SettingsShimmer(),
      const PlayerShimmer(),
      const ImageShimmer(),
    ];

    for (final shimmer in widgets) {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: shimmer)));
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.takeException(), isNull);
    }
  });
}
