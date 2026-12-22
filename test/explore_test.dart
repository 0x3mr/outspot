import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/core/navigation/app_router.dart';
import 'package:outspot/data/fixtures/sample_data.dart';
import 'package:outspot/data/repositories/mock_spot_repository.dart';
import 'package:outspot/data/repositories/spot_provider.dart';
import 'package:outspot/data/repositories/spot_repository.dart';
import 'package:outspot/features/explore/screens/explore_screen.dart';
import 'package:outspot/models/spot.dart';
import 'package:outspot/models/spot_filter.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets(
    'ExploreScreen plots valid markers from SpotProvider and skips invalid coords',
    (tester) async {
      final repo = _CustomSpotRepository([
        sampleSpots.first, // valid coords (30.0444, 31.2357)
        Spot(
          id: 'no-coords',
          author: sampleProfile,
          caption: 'No coordinates',
          createdAt: DateTime.utc(2026, 1, 2),
        ),
        Spot(
          id: 'invalid-coords',
          author: sampleProfile,
          caption: 'Out of range',
          latitude: 120.0,
          longitude: 31.0,
          createdAt: DateTime.utc(2026, 1, 1),
        ),
      ]);
      final provider = SpotProvider(repo);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: const MaterialApp(home: Scaffold(body: ExploreScreen())),
        ),
      );
      await tester.pumpAndSettle();

      final markerLayer = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
      expect(markerLayer.markers.length, 1);
      expect(find.text('Find a spot nearby'), findsOneWidget);
      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    },
  );

  testWidgets('the map loads matching spots beyond the first feed page', (
    tester,
  ) async {
    final repository = MockSpotRepository();
    for (var i = 0; i < 45; i++) {
      await repository.createSpot(
        Spot(
          id: 'extra-$i',
          author: sampleProfile,
          caption: 'Extra $i',
          tags: const ['quiet'],
          latitude: 30 + i / 1000,
          longitude: 31.2,
          createdAt: DateTime.utc(2025).add(Duration(hours: i)),
        ),
      );
    }
    final provider = SpotProvider(repository);
    addTearDown(provider.dispose);
    final tab = ValueNotifier(0);
    addTearDown(tab.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder(
              valueListenable: tab,
              builder: (_, index, _) => IndexedStack(
                index: index,
                children: const [Text('Feed'), ExploreScreen()],
              ),
            ),
          ),
        ),
      ),
    );
    await provider.loadSpots();
    await tester.pumpAndSettle();
    expect(provider.spots, hasLength(20), reason: 'the map is hidden');

    tab.value = 1;
    await tester.pumpAndSettle();
    expect(provider.spots, hasLength(51));
    expect(provider.hasMore, isFalse);
    List<Marker> markers() =>
        tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers;
    expect(markers().length, greaterThanOrEqualTo(45));

    await provider.applyFilter(const SpotFilter(tags: {'quiet'}));
    await tester.pumpAndSettle();
    expect(markers().length, provider.spots.length);
    expect(provider.spots.length, greaterThanOrEqualTo(45));
  });

  testWidgets('ExploreScreen distinguishes empty map and query error states', (
    tester,
  ) async {
    final emptyRepo = _CustomSpotRepository(const []);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => SpotProvider(emptyRepo),
        child: const MaterialApp(home: Scaffold(body: ExploreScreen())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No mapped spots yet'), findsOneWidget);

    final failingRepo = _FailingSpotRepository();
    await tester.pumpWidget(
      ChangeNotifierProvider(
        key: const Key('failing-provider'),
        create: (_) => SpotProvider(failingRepo),
        child: const MaterialApp(
          home: Scaffold(body: ExploreScreen(key: Key('failing-explore'))),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Could not load map spots'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('SpotDetailPage shows safe fallback when spotId is deleted', (
    tester,
  ) async {
    final repo = MockSpotRepository();
    await tester.pumpWidget(
      Provider<SpotRepository>.value(
        value: repo,
        child: const MaterialApp(home: SpotDetailPage(spotId: 'missing-id')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Spot not found'), findsOneWidget);
    expect(find.text('This spot may have been deleted.'), findsOneWidget);
  });
}

class _CustomSpotRepository extends MockSpotRepository {
  _CustomSpotRepository(this._items);

  final List<Spot> _items;

  @override
  Future<List<Spot>> listSpots({
    int limit = 20,
    DateTime? before,
    SpotFilter filter = SpotFilter.none,
  }) async => _items;
}

class _FailingSpotRepository extends MockSpotRepository {
  @override
  Future<List<Spot>> listSpots({
    int limit = 20,
    DateTime? before,
    SpotFilter filter = SpotFilter.none,
  }) async => throw StateError('network error');
}
