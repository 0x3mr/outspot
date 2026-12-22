import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/core/widgets/osm_attribution.dart';
import 'package:outspot/data/fixtures/sample_data.dart';
import 'package:outspot/features/create_spot/screens/create_spot_location_screen.dart';
import 'package:outspot/features/explore/screens/explore_screen.dart';
import 'package:outspot/features/explore/widgets/spot_marker_preview.dart';

void main() {
  Future<void> pump(WidgetTester tester, Size size, Widget home) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        ),
        home: home,
      ),
    );
    await tester.pumpAndSettle();
  }

  // hitTestable proves that nothing is painted on top of the attribution.
  final attribution = find.byType(OsmAttribution).hitTestable();

  for (final size in const [Size(320, 568), Size(430, 932)]) {
    testWidgets('Explore keeps the attribution clear at $size', (tester) async {
      await pump(tester, size, const Scaffold(body: ExploreScreen()));
      expect(attribution, findsOneWidget);
      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);

      final spot = sampleSpots.firstWhere((spot) => spot.latitude != null);
      await tester.tap(
        find.bySemanticsLabel(spot.placeName ?? spot.caption).first,
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      final card = find.byType(SpotMarkerPreview);
      expect(card, findsOneWidget);
      expect(attribution, findsOneWidget);
      expect(
        tester.getRect(attribution).bottom,
        lessThanOrEqualTo(tester.getRect(card).top),
      );
      expect(find.byTooltip('Re-centre map').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the location selector keeps it clear at $size', (
      tester,
    ) async {
      await pump(tester, size, const CreateSpotLocationScreen());
      expect(attribution, findsOneWidget);
      expect(
        tester
            .getRect(attribution)
            .overlaps(tester.getRect(find.byType(FloatingActionButton))),
        isFalse,
      );
    });
  }
}
