import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/data/fixtures/sample_data.dart';
import 'package:outspot/data/repositories/mock_spot_repository.dart';
import 'package:outspot/data/repositories/spot_provider.dart';
import 'package:outspot/features/explore/screens/explore_screen.dart';
import 'package:outspot/features/feed/screens/feed_screen.dart';
import 'package:outspot/features/feed/widgets/spot_card.dart';
import 'package:outspot/models/spot.dart';
import 'package:outspot/models/spot_filter.dart';
import 'package:provider/provider.dart';

Future<SpotProvider> _pump(
  WidgetTester tester,
  Widget screen, {
  MockSpotRepository? repository,
}) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final provider = SpotProvider(repository ?? MockSpotRepository());
  addTearDown(provider.dispose);
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: provider,
      child: MaterialApp(home: Scaffold(body: screen)),
    ),
  );
  await tester.pumpAndSettle();
  return provider;
}

const _refreshError = 'Could not update spots. Check your connection.';

void main() {
  testWidgets('bookmark follows persisted saves and unsaves on feed cards', (
    tester,
  ) async {
    final repo = MockSpotRepository(savedSpotIds: {'spot-1'});
    final provider = await _pump(tester, const FeedScreen(), repository: repo);
    final card = find.widgetWithText(SpotCard, 'Sample Cafe');
    Finder icon(IconData icon) =>
        find.descendant(of: card, matching: find.byIcon(icon));
    expect(icon(Icons.bookmark_rounded), findsOneWidget);
    await provider.unsaveSpot('spot-1');
    await tester.pump();
    expect(icon(Icons.bookmark_border_rounded), findsOneWidget);
    await provider.saveSpot('spot-1');
    await provider.loadSpots();
    await tester.pumpAndSettle();
    expect(icon(Icons.bookmark_rounded), findsOneWidget);
  });

  testWidgets('feed shows a no-match view, active chips, and recovers', (
    tester,
  ) async {
    final provider = await _pump(tester, const FeedScreen());
    await provider.applyFilter(
      const SpotFilter(tags: {'quiet'}, budget: '300_plus_egp', query: 'zzz'),
    );
    await tester.pumpAndSettle();

    expect(find.text('No matching spots'), findsOneWidget);
    expect(find.text('No spots yet'), findsNothing);
    expect(find.text('"zzz"'), findsOneWidget);
    expect(find.widgetWithText(InputChip, 'Quiet'), findsOneWidget);
    expect(find.widgetWithText(InputChip, '300+ EGP'), findsOneWidget);

    // Removing one chip keeps the others.
    await tester.tap(find.byTooltip('Remove "zzz"'));
    await tester.pumpAndSettle();
    expect(provider.filter.searchTerm, isEmpty);
    expect(provider.filter.tags, {'quiet'});
    expect(provider.filter.budget, '300_plus_egp');

    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(provider.filter.isEmpty, isTrue);
    expect(find.byType(InputChip), findsNothing);
    expect(find.byType(SpotCard), findsWidgets);
  });

  testWidgets('a failed filtered load is an error, not zero matches', (
    tester,
  ) async {
    final repository = _SwitchableRepository();
    final provider = await _pump(
      tester,
      const Column(
        children: [
          Expanded(child: FeedScreen()),
          Expanded(child: ExploreScreen()),
        ],
      ),
      repository: repository,
    );

    repository.offline = true;
    await provider.applyFilter(const SpotFilter(tags: {'quiet'}));
    await tester.pumpAndSettle();
    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.text('Could not load map spots'), findsOneWidget);
    expect(find.text('No matching spots'), findsNothing);
    expect(find.text('No spots match'), findsNothing);
    expect(find.widgetWithText(InputChip, 'Quiet'), findsNWidgets(2));

    repository.offline = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.byType(SpotCard), findsNWidgets(1));
    expect(find.text('Townhouse Bookshop'), findsWidgets);
  });

  testWidgets(
    'published spot stays consistent across feed, map and saved list until deletion',
    (tester) async {
      final repo = MockSpotRepository(savedSpotIds: const {});
      final provider = await _pump(
        tester,
        const Column(
          children: [
            Expanded(child: FeedScreen()),
            Expanded(child: ExploreScreen()),
          ],
        ),
        repository: repo,
      );
      final spot = Spot(
        id: 'garden',
        author: sampleProfile,
        caption: 'Jasmine courtyard',
        placeName: 'New Garden',
        createdAt: DateTime.utc(2026, 12, 17),
        latitude: 30.05,
        longitude: 31.24,
        tags: const ['quiet', 'outdoor'],
        budgetLabel: 'free',
      );
      await provider.createSpot(spot);
      await provider.saveSpot(spot.id);
      await tester.pumpAndSettle();
      expect(provider.spots.first.id, spot.id);
      expect(find.text('New Garden'), findsWidgets);
      expect((await repo.listSavedSpots()).single.id, spot.id);

      await provider.applyFilter(
        const SpotFilter(tags: {'quiet'}, budget: 'free', query: 'jasmine'),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SpotCard), findsOneWidget);
      expect(find.text('Jasmine courtyard'), findsWidgets);
      final pin = tester
          .widget<MarkerLayer>(find.byType(MarkerLayer))
          .markers
          .single;
      expect(pin.point.latitude, spot.latitude);
      expect(pin.point.longitude, spot.longitude);

      await provider.deleteSpot(spot.id);
      await tester.pumpAndSettle();
      expect(find.text('No matching spots'), findsOneWidget);
      expect(find.text('No spots match'), findsOneWidget);
      expect(await repo.listSavedSpots(), isEmpty);
      await provider.clearFilter();
      await tester.pumpAndSettle();
      expect(find.text('New Garden'), findsNothing);
      expect(
        tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers,
        hasLength(sampleSpots.length),
      );
    },
  );

  testWidgets('map shows a no-match status that clears the filters', (
    tester,
  ) async {
    final provider = await _pump(tester, const ExploreScreen());
    int markers() =>
        tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers.length;

    await provider.applyFilter(const SpotFilter(query: 'nothing here'));
    await tester.pumpAndSettle();
    expect(markers(), 0);
    expect(find.text('No spots match'), findsOneWidget);
    expect(find.text('No mapped spots yet'), findsNothing);

    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(provider.filter.isEmpty, isTrue);
    expect(markers(), sampleSpots.length);
  });

  testWidgets('a failed refresh keeps the spots and offers a retry', (
    tester,
  ) async {
    final repository = _SwitchableRepository();
    final provider = await _pump(
      tester,
      const FeedScreen(),
      repository: repository,
    );
    expect(find.byType(SpotCard), findsWidgets);

    repository.offline = true;
    await provider.loadSpots();
    await tester.pumpAndSettle();
    expect(find.byType(SpotCard), findsWidgets);
    expect(find.text(_refreshError), findsOneWidget);

    final retry = find.text('Retry');
    final foreground = DefaultTextStyle.of(tester.element(retry)).style.color!;
    final background = Theme.of(
      tester.element(retry),
    ).colorScheme.errorContainer;
    final luminance = [
      foreground.computeLuminance(),
      background.computeLuminance(),
    ]..sort();
    expect(
      (luminance.last + 0.05) / (luminance.first + 0.05),
      greaterThanOrEqualTo(4.5),
    );

    repository.offline = false;
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(find.text(_refreshError), findsNothing);
    expect(find.byType(SpotCard), findsWidgets);
  });

  testWidgets('the empty feed can be pulled to refresh', (tester) async {
    final repository = _SwitchableRepository()..empty = true;
    await _pump(tester, const FeedScreen(), repository: repository);
    expect(find.text('No spots yet'), findsOneWidget);

    repository.empty = false;
    await tester.fling(find.text('No spots yet'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.byType(SpotCard), findsWidgets);
  });
}

class _SwitchableRepository extends MockSpotRepository {
  bool offline = false;
  bool empty = false;

  @override
  Future<List<Spot>> listSpots({
    int limit = 20,
    DateTime? before,
    SpotFilter filter = SpotFilter.none,
  }) {
    if (offline) throw StateError('offline');
    if (empty) return Future.value(const <Spot>[]);
    return super.listSpots(limit: limit, before: before, filter: filter);
  }
}
