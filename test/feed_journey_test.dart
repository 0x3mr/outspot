import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/core/navigation/app_router.dart';
import 'package:outspot/data/fixtures/sample_data.dart';
import 'package:outspot/data/repositories/auth_provider.dart';
import 'package:outspot/data/repositories/auth_repository.dart';
import 'package:outspot/data/repositories/mock_auth_repository.dart';
import 'package:outspot/data/repositories/mock_spot_repository.dart';
import 'package:outspot/data/repositories/spot_provider.dart';
import 'package:outspot/data/repositories/spot_repository.dart';
import 'package:outspot/features/feed/screens/feed_screen.dart';
import 'package:outspot/features/feed/widgets/spot_card.dart';
import 'package:outspot/models/spot.dart';
import 'package:outspot/models/spot_filter.dart';
import 'package:provider/provider.dart';

class _DelayedFeed extends MockSpotRepository {
  final firstLoad = Completer<List<Spot>>();
  int calls = 0;

  @override
  Future<List<Spot>> listSpots({
    int limit = 20,
    DateTime? before,
    SpotFilter filter = SpotFilter.none,
  }) {
    calls++;
    if (calls == 1) return firstLoad.future;
    return super.listSpots(limit: limit, before: before, filter: filter);
  }
}

void main() {
  testWidgets(
    'feed retries a failed initial load and opens the selected detail',
    (tester) async {
      final repo = _DelayedFeed();
      final auth = MockAuthRepository();
      await auth.signIn(email: 'outspot@example.com', password: 'fixture');
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<AuthRepository>.value(value: auth),
            ChangeNotifierProvider(create: (_) => AuthProvider(auth)),
            Provider<SpotRepository>.value(value: repo),
            ChangeNotifierProvider(create: (_) => SpotProvider(repo)),
          ],
          child: const MaterialApp(
            onGenerateRoute: AppRouter.onGenerateRoute,
            home: Scaffold(body: FeedScreen()),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Loading spots'), findsOneWidget);
      expect(find.text('No spots yet'), findsNothing);
      repo.firstLoad.completeError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(find.text('Something went wrong'), findsOneWidget);
      expect(find.byType(SpotCard), findsNothing);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(repo.calls, 2);
      expect(find.text('Something went wrong'), findsNothing);
      final spot = sampleSpots.first;
      await tester.tap(find.text(spot.placeName!));
      await tester.pumpAndSettle();
      expect(find.byType(SpotDetailPage), findsOneWidget);
      expect(find.text(spot.caption), findsOneWidget);
      expect(find.byTooltip('Delete spot'), findsOneWidget);
      await tester.tap(find.byTooltip('Delete spot'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(await repo.getSpot(spot.id), isNotNull);
      await tester.tap(find.byTooltip('Delete spot'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(await repo.getSpot(spot.id), isNull);
      expect(find.byType(FeedScreen), findsOneWidget);
      expect(find.text(spot.placeName!), findsNothing);
      expect(find.byType(SpotCard), findsWidgets);
    },
  );
}
