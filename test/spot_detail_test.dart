import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/data/fixtures/sample_data.dart';
import 'package:outspot/data/repositories/auth_provider.dart';
import 'package:outspot/data/repositories/auth_repository.dart';
import 'package:outspot/data/repositories/mock_auth_repository.dart';
import 'package:outspot/data/repositories/mock_spot_repository.dart';
import 'package:outspot/data/repositories/spot_provider.dart';
import 'package:outspot/data/repositories/spot_repository.dart';
import 'package:outspot/features/spot_detail/widgets/spot_detail_view.dart';
import 'package:outspot/models/spot.dart';
import 'package:provider/provider.dart';

void main() {
  Widget wrapDetail({
    required Spot spot,
    required MockSpotRepository spotRepository,
    required MockAuthRepository authRepository,
  }) {
    return MultiProvider(
      providers: [
        Provider<AuthRepository>.value(value: authRepository),
        ChangeNotifierProvider(create: (_) => AuthProvider(authRepository)),
        Provider<SpotRepository>.value(value: spotRepository),
        ChangeNotifierProvider(create: (_) => SpotProvider(spotRepository)),
      ],
      child: MaterialApp(
        home: Scaffold(body: SpotDetailView(spot: spot)),
      ),
    );
  }

  testWidgets('like, save, and comment actions persist via repository', (
    tester,
  ) async {
    final spotRepo = MockSpotRepository(savedSpotIds: const {});
    final authRepo = MockAuthRepository();
    final spot = sampleSpots.first; // spot-1, likeCount: 24, owner: profile-1

    await tester.pumpWidget(
      wrapDetail(
        spot: spot,
        spotRepository: spotRepo,
        authRepository: authRepo,
      ),
    );
    await tester.pumpAndSettle();

    // Like & unlike
    expect(find.text('24'), findsOneWidget);
    await tester.tap(find.text('24'));
    await tester.pumpAndSettle();
    expect(find.text('25'), findsOneWidget);
    expect(await spotRepo.isSpotLiked(spot.id), isTrue);

    await tester.tap(find.text('25'));
    await tester.pumpAndSettle();
    expect(find.text('24'), findsOneWidget);
    expect(await spotRepo.isSpotLiked(spot.id), isFalse);

    // Save & unsave
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Saved'), findsOneWidget);
    expect(await spotRepo.isSpotSaved(spot.id), isTrue);

    await tester.tap(find.text('Saved'));
    await tester.pumpAndSettle();
    expect(find.text('Save'), findsOneWidget);
    expect(await spotRepo.isSpotSaved(spot.id), isFalse);

    // Reject whitespace-only comment, accept valid comment
    await tester.ensureVisible(find.byTooltip('Post comment'));
    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.byTooltip('Post comment'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a comment before sending.'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 3));

    await tester.enterText(find.byType(TextField), 'Great coffee here!');
    await tester.ensureVisible(find.byTooltip('Post comment'));
    await tester.tap(find.byTooltip('Post comment'));
    await tester.pumpAndSettle();
    expect(find.text('Great coffee here!'), findsOneWidget);
  });

  testWidgets('owner sees edit/delete controls while non-owner does not', (
    tester,
  ) async {
    final spotRepo = MockSpotRepository();
    final authRepo = MockAuthRepository();
    await authRepo.signIn(email: 'outspot@example.com', password: 'password');

    // Own spot (author = profile-1)
    await tester.pumpWidget(
      wrapDetail(
        spot: sampleSpots.first,
        spotRepository: spotRepo,
        authRepository: authRepo,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Edit spot'), findsOneWidget);
    expect(find.byTooltip('Delete spot'), findsOneWidget);

    // Other user's spot (author = profile-2)
    final otherSpot = sampleSpots.firstWhere(
      (s) => s.author.id != sampleProfile.id,
    );
    await tester.pumpWidget(
      wrapDetail(
        spot: otherSpot,
        spotRepository: spotRepo,
        authRepository: authRepo,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Edit spot'), findsNothing);
    expect(find.byTooltip('Delete spot'), findsNothing);
  });

  testWidgets('owner edit uses vocabulary chips and normalizes old labels', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final spotRepo = MockSpotRepository();
    final authRepo = MockAuthRepository();
    await authRepo.signIn(email: 'outspot@example.com', password: 'password');
    final legacy = Spot(
      id: sampleSpots.first.id,
      author: sampleProfile,
      caption: 'Old row',
      createdAt: sampleSpots.first.createdAt,
      tags: const ['Peaceful', 'rooftop'],
      budgetLabel: 'Under 100 EGP',
    );
    await spotRepo.editSpot(legacy);

    await tester.pumpWidget(
      wrapDetail(
        spot: legacy,
        spotRepository: spotRepo,
        authRepository: authRepo,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Edit spot'));
    await tester.pumpAndSettle();
    expect(find.text('Tags (comma-separated)'), findsNothing);

    final dialog = find.byType(AlertDialog);
    await tester.tap(find.descendant(of: dialog, matching: find.text('Quiet')));
    await tester.pump();
    await tester.tap(find.descendant(of: dialog, matching: find.text('Free')));
    await tester.pump();
    await tester.tap(find.descendant(of: dialog, matching: find.text('Save')));
    await tester.pumpAndSettle();

    final stored = (await spotRepo.getSpot(legacy.id))!;
    expect(stored.tags, unorderedEquals(['peaceful', 'rooftop', 'quiet']));
    expect(stored.budgetLabel, 'free');
  });
}
