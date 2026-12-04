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
import 'package:outspot/features/feed/widgets/spot_card.dart';
import 'package:outspot/features/profile/screens/profile_screen.dart';
import 'package:outspot/features/profile/widgets/profile_view.dart';
import 'package:outspot/models/profile.dart';
import 'package:outspot/models/spot.dart';
import 'package:outspot/models/spot_filter.dart';
import 'package:provider/provider.dart';

void main() {
  group('ProfileView', () {
    testWidgets('shows identity, join date, and stats for many posts', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          ProfileView(
            profile: _profile,
            spots: [for (var i = 0; i < 5; i++) _spot('spot-$i', likes: 10)],
          ),
        ),
      );

      expect(find.text('Maya Hassan'), findsOneWidget);
      expect(find.text('@maya_h'), findsWidgets);
      expect(find.text('Joined March 2026'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.text('Posts'), findsOneWidget);
      expect(find.text('50'), findsOneWidget);
      expect(find.text('Likes received'), findsOneWidget);
    });

    testWidgets('zero posts shows an empty state', (tester) async {
      var createTapped = false;
      await tester.pumpWidget(
        _wrap(
          ProfileView(
            profile: _profile,
            spots: const [],
            onCreateSpot: () => createTapped = true,
          ),
        ),
      );

      await tester.ensureVisible(find.text('Create a spot'));
      await tester.pumpAndSettle();
      expect(find.text('No spots yet'), findsOneWidget);
      await tester.tap(find.text('Create a spot'));
      expect(createTapped, isTrue);
    });

    testWidgets('missing avatar and bio fall back cleanly', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const ProfileView(
            profile: Profile(id: 'p', username: 'no_extras'),
            spots: [],
          ),
        ),
      );

      expect(find.byIcon(Icons.person), findsOneWidget);
      expect(find.text('no_extras'), findsOneWidget);
      expect(find.textContaining('Joined'), findsNothing);
    });

    testWidgets('long names and bios fit a narrow phone', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrap(
          ProfileView(
            profile: Profile(
              id: 'p',
              username: 'a_very_long_username_here',
              displayName: 'An Exceptionally Long Display Name ' * 3,
              bio: 'I love finding hidden places around the city. ' * 4,
              joinedAt: DateTime.utc(2026, 3, 2),
            ),
            spots: [_spot('spot-1')],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });
  });

  group('Profile spots', () {
    testWidgets('lists every own spot even when the feed filter hides them', (
      tester,
    ) async {
      final repo = MockSpotRepository();
      final own = await repo.listSpotsByAuthor(sampleProfile.id);
      expect(own, isNotEmpty);
      await _pumpProfileScreen(
        tester,
        spotRepository: repo,
        size: const Size(800, 12000),
      );

      final context = tester.element(find.byType(ProfileScreen));
      await context.read<SpotProvider>().applyFilter(
        const SpotFilter(query: 'no spot matches this'),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SpotCard), findsNWidgets(own.length));
    });

    testWidgets('a failed load shows an error that retries', (tester) async {
      final repo = _FlakyProfileSpotsRepository();
      await _pumpProfileScreen(
        tester,
        spotRepository: repo,
        size: const Size(800, 2400),
      );

      expect(
        find.text('Could not load your spots. Please try again.'),
        findsOneWidget,
      );
      expect(find.text('No spots yet'), findsNothing);

      repo.fail = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.byType(SpotCard), findsWidgets);
    });
  });

  group('Edit profile', () {
    testWidgets('save stays disabled until something changes', (tester) async {
      await _openEditProfile(tester);

      final save = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Save changes'),
      );
      expect(save.onPressed, isNull);
    });

    testWidgets('saved changes appear on the profile', (tester) async {
      await _openEditProfile(tester);

      await tester.enterText(_field('Display name'), 'Maya Explorer');
      await tester.enterText(_field('Bio'), 'Rooftops and riverside walks.');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(find.text('Maya Explorer'), findsOneWidget);
      expect(find.text('Rooftops and riverside walks.'), findsOneWidget);
      expect(find.text('Profile updated'), findsOneWidget);
    });

    testWidgets('a failed save keeps the form and edits for a retry', (
      tester,
    ) async {
      final authRepository = _FlakyAuthRepository();
      await _openEditProfile(tester, authRepository: authRepository);

      await tester.enterText(_field('Display name'), 'Maya Explorer');
      await tester.pump();
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Could not update profile.'), findsOneWidget);
      expect(find.text('Maya Explorer'), findsOneWidget);
      expect(find.text('Profile updated'), findsNothing);

      authRepository.fail = false;
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(find.text('Profile updated'), findsOneWidget);
      expect(find.text('Maya Explorer'), findsOneWidget);
    });

    testWidgets('cancel discards edits', (tester) async {
      await _openEditProfile(tester);

      await tester.enterText(_field('Display name'), 'Changed name');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('Changed name'), findsNothing);
      expect(find.text('Outspot Explorer'), findsOneWidget);
    });

    testWidgets('invalid username and long bio are rejected', (tester) async {
      await _openEditProfile(tester);

      await tester.enterText(_field('Username'), 'no spaces allowed');
      await tester.enterText(_field('Bio'), 'x' * 161);
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(
        find.text('Use 3-20 letters, numbers, or underscores'),
        findsOneWidget,
      );
      expect(find.text('Keep your bio under 160 characters'), findsOneWidget);
      expect(find.text('Edit profile'), findsWidgets);
    });
  });
}

final _profile = Profile(
  id: 'profile-maya',
  username: 'maya_h',
  displayName: 'Maya Hassan',
  bio: 'Weekend wanderer.',
  joinedAt: DateTime.utc(2026, 3, 2),
);

Spot _spot(String id, {int likes = 0}) => Spot(
  id: id,
  author: _profile,
  caption: 'Caption for $id',
  placeName: 'Place $id',
  likeCount: likes,
  createdAt: DateTime.utc(2026, 4, 1),
);

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

Finder _field(String label) => find.widgetWithText(TextFormField, label);

Future<void> _openEditProfile(
  WidgetTester tester, {
  AuthRepository? authRepository,
}) async {
  await _pumpProfileScreen(tester, authRepository: authRepository);
  await tester.tap(find.text('Edit profile'));
  await tester.pumpAndSettle();
}

Future<void> _pumpProfileScreen(
  WidgetTester tester, {
  AuthRepository? authRepository,
  SpotRepository? spotRepository,
  Size size = const Size(800, 1400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<SpotRepository>(
          create: (_) => spotRepository ?? MockSpotRepository(),
        ),
        ChangeNotifierProvider(
          create: (context) => SpotProvider(context.read<SpotRepository>()),
        ),
        Provider<AuthRepository>(
          create: (_) => authRepository ?? MockAuthRepository(),
        ),
        ChangeNotifierProvider(
          create: (context) => AuthProvider(context.read<AuthRepository>()),
        ),
      ],
      child: const MaterialApp(
        onGenerateRoute: AppRouter.onGenerateRoute,
        home: Scaffold(body: ProfileScreen()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _FlakyAuthRepository extends MockAuthRepository {
  bool fail = true;

  @override
  Future<Profile> updateProfile(Profile profile) {
    if (fail) throw StateError('offline');
    return super.updateProfile(profile);
  }
}

class _FlakyProfileSpotsRepository extends MockSpotRepository {
  bool fail = true;

  @override
  Future<List<Spot>> listSpotsByAuthor(String authorId) async {
    if (fail) throw StateError('offline');
    return super.listSpotsByAuthor(authorId);
  }
}
