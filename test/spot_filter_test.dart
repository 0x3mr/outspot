import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/data/fixtures/sample_data.dart';
import 'package:outspot/data/repositories/mock_spot_repository.dart';
import 'package:outspot/data/repositories/spot_provider.dart';
import 'package:outspot/features/explore/screens/explore_screen.dart';
import 'package:outspot/features/feed/screens/feed_screen.dart';
import 'package:outspot/features/feed/widgets/spot_card.dart';
import 'package:outspot/features/search/widgets/spot_filter_sheet.dart';
import 'package:outspot/models/spot.dart';
import 'package:outspot/models/spot_filter.dart';
import 'package:provider/provider.dart';

void main() {
  group('SpotFilter', () {
    test('needs every selected tag, the budget, and the search term', () {
      final cafe = sampleSpots.first; // good_for_studying, affordable, <100
      expect(SpotFilter.none.matches(cafe), isTrue);
      expect(const SpotFilter(tags: {'affordable'}).matches(cafe), isTrue);
      expect(
        const SpotFilter(tags: {'affordable', 'outdoor'}).matches(cafe),
        isFalse,
      );
      expect(const SpotFilter(budget: 'under_100_egp').matches(cafe), isTrue);
      expect(const SpotFilter(budget: 'free').matches(cafe), isFalse);
      expect(const SpotFilter(query: 'sample CAFE').matches(cafe), isTrue);
      expect(const SpotFilter(query: 'discover').matches(cafe), isTrue);
      expect(const SpotFilter(query: 'rooftop').matches(cafe), isFalse);
    });

    test('search term drops characters that are not letters or digits', () {
      expect(const SpotFilter(query: ' a,b (c)% ').searchTerm, 'a b c');
      expect(const SpotFilter(query: ' ,% ').isEmpty, isTrue);
      expect(
        const SpotFilter(tags: {'a', 'b'}, budget: 'free'),
        const SpotFilter(tags: {'b', 'a'}, budget: 'free'),
      );
    });
  });

  group('SpotProvider filters', () {
    test('applies filters through the repository and clears them', () async {
      final provider = SpotProvider(MockSpotRepository());
      await provider.loadSpots();
      expect(provider.spots, hasLength(sampleSpots.length));

      await provider.applyFilter(const SpotFilter(tags: {'outdoor'}));
      expect(provider.spots.map((s) => s.id), ['spot-2', 'spot-3', 'spot-5']);

      await provider.applyFilter(
        const SpotFilter(tags: {'outdoor'}, budget: 'free'),
      );
      expect(provider.spots.map((s) => s.id), ['spot-2']);

      await provider.applyFilter(const SpotFilter(query: 'zzz'));
      expect(provider.spots, isEmpty);
      expect(provider.error, isNull);

      await provider.clearFilter();
      expect(provider.filter.isEmpty, isTrue);
      expect(provider.spots, hasLength(sampleSpots.length));
      provider.dispose();
    });

    test('paginates filtered results without duplicates', () async {
      final provider = SpotProvider(MockSpotRepository(), pageSize: 2);
      await provider.applyFilter(const SpotFilter(tags: {'outdoor'}));
      expect(provider.spots, hasLength(2));
      expect(provider.hasMore, isTrue);
      await provider.loadMoreSpots();
      expect(provider.spots.map((s) => s.id), ['spot-2', 'spot-3', 'spot-5']);
      await provider.loadMoreSpots();
      expect(provider.spots.map((s) => s.id).toSet(), hasLength(3));
      provider.dispose();
    });

    test('drops a spot edited out of the active filter', () async {
      final provider = SpotProvider(MockSpotRepository());
      await provider.applyFilter(const SpotFilter(budget: 'free'));
      final garden = provider.spots.firstWhere((s) => s.id == 'spot-2');
      await provider.editSpot(
        Spot(
          id: garden.id,
          author: garden.author,
          caption: garden.caption,
          createdAt: garden.createdAt,
          tags: garden.tags,
          budgetLabel: '300_plus_egp',
        ),
      );
      expect(provider.spots.map((s) => s.id), isNot(contains('spot-2')));
      provider.dispose();
    });
  });

  testWidgets('feed and map follow the same filter from either surface', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = SpotProvider(MockSpotRepository());
    addTearDown(provider.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                Expanded(child: FeedScreen()),
                Expanded(child: ExploreScreen()),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    int markers() =>
        tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers.length;
    expect(markers(), sampleSpots.length);

    // Search from the feed's bar.
    await tester.enterText(find.byType(TextField).first, 'park');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.byType(SpotCard), findsOneWidget);
    expect(find.text('Al-Azhar Park'), findsOneWidget);
    expect(markers(), 1);
    // The map's bar shows the same query.
    expect(find.widgetWithText(TextField, 'park'), findsNWidgets(2));

    // Clear search, then pick a tag and budget from the map's filter sheet.
    await tester.tap(find.byTooltip('Clear search').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Filters').last);
    await tester.pumpAndSettle();
    Finder inSheet(String text) => find.descendant(
      of: find.byType(SpotFilterSheet),
      matching: find.text(text),
    );
    await tester.tap(inSheet('Outdoor'));
    await tester.tap(inSheet('Under 100 EGP'));
    await tester.tap(find.text('Show results'));
    await tester.pumpAndSettle();
    expect(provider.filter.tags, {'outdoor'});
    expect(provider.filter.budget, 'under_100_egp');
    expect(markers(), 1);
    expect(find.text('2'), findsNWidgets(2)); // badge on both bars

    await tester.tap(find.byTooltip('Filters').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(provider.filter.isEmpty, isTrue);
    expect(markers(), sampleSpots.length);
  });
}
