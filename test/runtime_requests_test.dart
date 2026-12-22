import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/core/navigation/app_router.dart';
import 'package:outspot/core/widgets/spot_photo.dart';
import 'package:outspot/data/repositories/auth_provider.dart';
import 'package:outspot/data/repositories/mock_auth_repository.dart';
import 'package:outspot/data/repositories/mock_spot_repository.dart';
import 'package:outspot/data/repositories/spot_provider.dart';
import 'package:outspot/data/repositories/spot_repository.dart';
import 'package:outspot/features/explore/screens/explore_screen.dart';
import 'package:outspot/features/navigation/main_navigation_shell.dart';
import 'package:outspot/models/comment.dart';
import 'package:outspot/models/spot.dart';
import 'package:outspot/models/spot_filter.dart';
import 'package:provider/provider.dart';

/// Counts reads, and can hold feed loads open.
class _Counting extends MockSpotRepository {
  final calls = <String, int>{};
  Completer<void>? hold;

  void _count(String name) => calls[name] = (calls[name] ?? 0) + 1;

  @override
  Future<List<Spot>> listSpots({
    int limit = 20,
    DateTime? before,
    SpotFilter filter = SpotFilter.none,
  }) async {
    _count('feed');
    await hold?.future;
    return super.listSpots(limit: limit, before: before, filter: filter);
  }

  @override
  Future<List<Spot>> listSpotsByAuthor(String authorId) {
    _count('profile');
    return super.listSpotsByAuthor(authorId);
  }

  @override
  Future<List<Spot>> listSavedSpots() {
    _count('saved');
    return super.listSavedSpots();
  }

  @override
  Future<List<Comment>> listComments(String spotId) {
    _count('comments');
    return super.listComments(spotId);
  }
}

void main() {
  testWidgets('tabs load once, on first visit, and survive navigation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _Counting();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<SpotRepository>.value(value: repository),
          ChangeNotifierProvider(create: (_) => SpotProvider(repository)),
          ChangeNotifierProvider(
            create: (_) => AuthProvider(MockAuthRepository()),
          ),
        ],
        child: const MaterialApp(
          onGenerateRoute: AppRouter.onGenerateRoute,
          home: MainNavigationShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(repository.calls, {'feed': 1});
    expect(find.byType(ExploreScreen, skipOffstage: false), findsNothing);

    for (var round = 0; round < 3; round++) {
      for (final tab in ['Explore', 'Saved', 'Profile', 'Feed']) {
        await tester.tap(
          find.descendant(
            of: find.byType(BottomAppBar),
            matching: find.text(tab),
          ),
        );
        await tester.pumpAndSettle();
      }
    }
    expect(repository.calls, {'feed': 1, 'saved': 1, 'profile': 1});

    // Each visit to a detail screen loads that detail and nothing else.
    for (var visit = 1; visit <= 3; visit++) {
      await tester.tap(find.byType(SpotPhoto).first);
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(repository.calls, {
        'feed': 1,
        'saved': 1,
        'profile': 1,
        'comments': visit,
      });
    }
    expect(tester.takeException(), isNull);
  });

  test('refresh joins a running load, while loadSpots starts over', () async {
    final repository = _Counting()..hold = Completer();
    final provider = SpotProvider(repository);
    addTearDown(provider.dispose);
    final loads = [provider.refresh(), provider.refresh(), provider.refresh()];
    expect(repository.calls['feed'], 1);
    // Publishing must not settle for a list requested before the new spot.
    loads.add(provider.loadSpots());
    expect(repository.calls['feed'], 2);
    repository.hold!.complete();
    await Future.wait(loads);
    expect(provider.isLoading, isFalse);
    expect(provider.spots, isNotEmpty);

    await provider.refresh();
    expect(repository.calls['feed'], 3);
  });

  testWidgets('a failed photo keeps its space and decodes at display size', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: Column(
          children: [
            SpotPhoto(reference: 'https://example.test/a.jpg', height: 175),
            SpotPhoto(reference: null, height: 175),
          ],
        ),
      ),
    );
    final image = tester.widget<Image>(find.byType(Image)).image as ResizeImage;
    expect(image.width, 800);
    expect(find.bySemanticsLabel('Loading photo'), findsOneWidget);
    expect(tester.getSize(find.byType(SpotPhoto).first).height, 175);

    await tester.pumpAndSettle();
    expect(find.text('Outspot place preview'), findsNWidgets(2));
    expect(tester.getSize(find.byType(SpotPhoto).first).height, 175);
  });
}
