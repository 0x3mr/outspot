import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/data/fixtures/sample_data.dart';
import 'package:outspot/data/repositories/auth_error_messages.dart';
import 'package:outspot/data/repositories/auth_provider.dart';
import 'package:outspot/data/repositories/auth_repository.dart';
import 'package:outspot/data/repositories/mock_auth_repository.dart';
import 'package:outspot/data/repositories/mock_spot_repository.dart';
import 'package:outspot/data/repositories/spot_provider.dart';
import 'package:outspot/data/repositories/spot_repository.dart';
import 'package:outspot/features/spot_detail/widgets/spot_detail_view.dart';
import 'package:outspot/models/comment.dart';
import 'package:outspot/models/profile.dart';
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

  testWidgets('share opens the system sheet with the place and a map link', (
    tester,
  ) async {
    const channel = MethodChannel('dev.fluttercommunity.plus/share');
    final messenger = tester.binding.defaultBinaryMessenger;
    MethodCall? call;
    messenger.setMockMethodCallHandler(channel, (request) async {
      call = request;
      return 'dev.fluttercommunity.plus/share/unavailable';
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(
      wrapDetail(
        spot: sampleSpots.first,
        spotRepository: MockSpotRepository(),
        authRepository: MockAuthRepository(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Share'));
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();
    expect(call!.method, 'share');
    final text = (call!.arguments as Map)['text'] as String;
    expect(text, startsWith('Sample Cafe\n${sampleSpots.first.caption}\n'));
    expect(text, contains('openstreetmap.org/?mlat=30.0444&mlon=31.2357#map='));

    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(code: 'none'),
    );
    await tester.tap(find.text('Share'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Could not open sharing. Try again.'), findsOneWidget);
    await tester.pumpAndSettle();
  });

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
    // Scroll the lazy detail list until the composer is built.
    await tester.scrollUntilVisible(
      find.byTooltip('Post comment'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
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
    final posted = await spotRepo.listComments(spot.id);
    expect(posted.where((c) => c.text == 'Great coffee here!'), hasLength(1));
  });

  testWidgets('failed writes preserve the draft and counts until retry', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = _OfflineWrites();
    final spot = sampleSpots.first;
    final before = await repo.listComments(spot.id);
    await tester.pumpWidget(
      wrapDetail(
        spot: spot,
        spotRepository: repo,
        authRepository: MockAuthRepository(),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> rejected(Finder action, String message) async {
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 3));
    }

    await rejected(find.text('24'), 'Could not update like. Try again.');
    expect(find.text('24'), findsOneWidget);
    expect(await repo.isSpotLiked(spot.id), isFalse);
    await rejected(
      find.text('Save'),
      'Could not update saved places. Try again.',
    );
    expect(find.text('Save'), findsOneWidget);
    expect(await repo.isSpotSaved(spot.id), isFalse);

    final send = find.byTooltip('Post comment');
    await tester.enterText(find.byType(TextField), 'x' * 2001);
    await rejected(send, 'Comment exceeds 2000 characters.');
    expect(repo.attempts, 0);
    await tester.enterText(find.byType(TextField), '  Still here  ');
    await rejected(send, 'Could not post comment. Try again.');
    expect(repo.attempts, 1);
    expect(find.text('  Still here  '), findsOneWidget);
    expect(await repo.listComments(spot.id), before);

    repo.offline = false;
    for (final action in [send, find.text('24'), find.text('Save')]) {
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();
    }
    expect(find.text('25'), findsOneWidget);
    expect(find.text('Saved'), findsOneWidget);
    expect(await repo.isSpotSaved(spot.id), isTrue);
    expect(await repo.isSpotLiked(spot.id), isTrue);
    expect(find.text('  Still here  '), findsNothing);
    final comments = await repo.listComments(spot.id);
    expect(comments, hasLength(before.length + 1));
    expect(comments.where((c) => c.text == 'Still here'), hasLength(1));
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

  testWidgets('saving a typed edit closes the dialog without errors', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final spotRepo = MockSpotRepository();
    final authRepo = MockAuthRepository();
    await authRepo.signIn(email: 'outspot@example.com', password: 'password');

    await tester.pumpWidget(
      wrapDetail(
        spot: sampleSpots.first,
        spotRepository: spotRepo,
        authRepository: authRepo,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Edit spot'));
    await tester.pumpAndSettle();

    final dialog = find.byType(AlertDialog);
    final caption = find.descendant(
      of: dialog,
      matching: find.widgetWithText(TextField, 'Caption'),
    );
    await tester.enterText(caption, 'Edited caption');
    await tester.pump();
    await tester.tap(find.descendant(of: dialog, matching: find.text('Save')));
    // Step through the dialog's exit animation: its text fields must still
    // have live controllers while they are on screen.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Edited caption'), findsOneWidget);
    final stored = (await spotRepo.getSpot(sampleSpots.first.id))!;
    expect(stored.caption, 'Edited caption');
  });

  testWidgets('retry after a failed load also restores liked and saved state', (
    tester,
  ) async {
    final spot = sampleSpots.first;
    final spotRepo = _FlakyDetailRepository(savedSpotIds: {spot.id});
    await spotRepo.likeSpot(spot.id);
    spotRepo.failComments = true;
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      wrapDetail(
        spot: spot,
        spotRepository: spotRepo,
        authRepository: MockAuthRepository(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Could not load comments. Please try again.'), findsOne);

    spotRepo.failComments = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('25'), findsOneWidget);
    // Tapping like now unlikes, matching what the repository holds.
    await tester.tap(find.text('25'));
    await tester.pumpAndSettle();
    expect(await spotRepo.isSpotLiked(spot.id), isFalse);
  });

  testWidgets('comments show the author display name, else the username', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final spot = sampleSpots.first;
    final spotRepo = MockSpotRepository();
    final named = Profile(
      id: 'profile-b',
      username: 'qa_bravo',
      displayName: 'Bravo Tester',
      joinedAt: DateTime.utc(2026, 12, 5),
    );
    final unnamed = Profile(
      id: 'profile-c',
      username: 'no_name_yet',
      joinedAt: DateTime.utc(2026, 12, 5),
    );
    for (final (index, author) in [named, unnamed].indexed) {
      await spotRepo.addComment(
        Comment(
          id: 'comment-name-$index',
          spotId: spot.id,
          author: author,
          text: 'Comment $index',
          createdAt: DateTime.utc(2026, 12, 5, 10, index),
        ),
      );
    }

    await tester.pumpWidget(
      wrapDetail(
        spot: spot,
        spotRepository: spotRepo,
        authRepository: MockAuthRepository(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bravo Tester'), findsOneWidget);
    expect(find.text('@no_name_yet'), findsOneWidget);
  });

  testWidgets('commenting without a loaded profile is refused', (tester) async {
    final spot = sampleSpots.first;
    final spotRepo = MockSpotRepository();
    final authRepo = _NoProfileAuthRepository();
    final before = (await spotRepo.listComments(spot.id)).length;
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AuthRepository>.value(value: authRepo),
          ChangeNotifierProvider(create: (_) => AuthProvider(authRepo)),
          Provider<SpotRepository>.value(value: spotRepo),
          ChangeNotifierProvider(create: (_) => SpotProvider(spotRepo)),
        ],
        child: MaterialApp(
          home: Scaffold(body: SpotDetailView(spot: spot)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, 'Lovely view');
    await tester.tap(find.byTooltip('Post comment'));
    await tester.pumpAndSettle();

    expect(find.text(AuthErrorMessages.missingProfile), findsOneWidget);
    expect((await spotRepo.listComments(spot.id)).length, before);
  });
}

class _FlakyDetailRepository extends MockSpotRepository {
  _FlakyDetailRepository({super.savedSpotIds});

  bool failComments = false;

  @override
  Future<List<Comment>> listComments(String spotId) async {
    if (failComments) throw StateError('offline');
    return super.listComments(spotId);
  }
}

/// Signed in against a backend, but the profile row could not be loaded.
class _NoProfileAuthRepository extends MockAuthRepository {
  @override
  bool get requiresAuthentication => true;

  @override
  bool get hasSession => true;

  @override
  Future<Profile?> currentProfile() async => null;
}

class _OfflineWrites extends MockSpotRepository {
  _OfflineWrites() : super(savedSpotIds: const {});
  bool offline = true;
  int attempts = 0;

  @override
  Future<void> likeSpot(String id) async {
    if (offline) throw StateError('offline');
    return super.likeSpot(id);
  }

  @override
  Future<void> saveSpot(String id) async {
    if (offline) throw StateError('offline');
    return super.saveSpot(id);
  }

  @override
  Future<Comment> addComment(Comment comment) async {
    attempts++;
    if (offline) throw StateError('offline');
    return super.addComment(comment);
  }
}
