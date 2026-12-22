import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:outspot/core/navigation/app_router.dart';
import 'package:outspot/core/widgets/app_state_widgets.dart';
import 'package:outspot/data/repositories/auth_error_messages.dart';
import 'package:outspot/data/repositories/auth_provider.dart';
import 'package:outspot/data/repositories/auth_repository.dart';
import 'package:outspot/data/repositories/mock_auth_repository.dart';
import 'package:outspot/data/repositories/mock_spot_repository.dart';
import 'package:outspot/data/repositories/spot_provider.dart';
import 'package:outspot/data/repositories/spot_repository.dart';
import 'package:outspot/features/create_spot/screens/create_spot_details_screen.dart';
import 'package:outspot/features/create_spot/screens/create_spot_location_screen.dart';
import 'package:outspot/features/create_spot/screens/create_spot_review_screen.dart';
import 'package:outspot/models/profile.dart';
import 'package:outspot/models/spot.dart';
import 'package:provider/provider.dart';

import 'fixtures/photo.dart';

void main() {
  testWidgets(
    'location screen updates coordinates from locateUser and keeps manual confirm',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: CreateSpotLocationScreen(
            locateUser: () async => const LatLng(31.2001, 29.9187),
          ),
        ),
      );

      await tester.tap(find.byTooltip('Center on my location'));
      await tester.pumpAndSettle();

      expect(find.text('31.2001°, 29.9187°'), findsOneWidget);
      expect(find.text('Confirm location'), findsOneWidget);
    },
  );

  testWidgets('a location lookup that never answers times out with a message', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CreateSpotLocationScreen(
          locateUser: () => Completer<LatLng?>().future,
        ),
      ),
    );

    await tester.tap(find.byTooltip('Center on my location'));
    await tester.pump(const Duration(seconds: 11));
    await tester.pump();

    expect(
      find.text('Could not get your location. Pan the map manually instead.'),
      findsOneWidget,
    );
    expect(find.text('Confirm location'), findsOneWidget);
  });

  testWidgets(
    'details screen requires a photo, preserves fields on cancel, and previews picked image',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var returnNull = true;
      await tester.pumpWidget(
        MaterialApp(
          home: CreateSpotDetailsScreen(
            pickImage: (_) async => returnNull
                ? null
                : XFile.fromData(
                    samplePngBytes,
                    name: 'spot.png',
                    mimeType: 'image/png',
                  ),
          ),
        ),
      );

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Place name (optional)'),
        'Quiet Rooftop',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Caption'),
        'Breezy sunset view.',
      );
      await tester.pumpAndSettle();

      // Cancel picker -> form fields remain intact
      await tester.tap(find.text('Choose from Gallery'));
      await tester.pumpAndSettle();
      expect(find.text('Quiet Rooftop'), findsOneWidget);
      expect(find.text('Breezy sunset view.'), findsOneWidget);

      // Submitting without photo shows inline validation
      await tester.ensureVisible(find.text('Preview spot'));
      await tester.tap(find.text('Preview spot'));
      await tester.pumpAndSettle();
      expect(find.text('Please add a photo of your spot.'), findsOneWidget);

      // Picking a photo shows Image.memory preview and Replace/Retake controls
      returnNull = false;
      await tester.ensureVisible(find.text('Choose from Gallery'));
      await tester.tap(find.text('Choose from Gallery'));
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Replace'), findsOneWidget);
    },
  );

  testWidgets(
    'review screen validates, prevents double-taps, and cleans up photo on insert failure',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _TrackingSpotRepository();
      final authRepo = MockAuthRepository();
      await authRepo.signIn(email: 'outspot@example.com', password: 'password');

      // 1. Invalid args (missing coordinates) does not call upload or create
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<AuthRepository>.value(value: authRepo),
            ChangeNotifierProvider(create: (_) => AuthProvider(authRepo)),
            Provider<SpotRepository>.value(value: repo),
            ChangeNotifierProvider(create: (_) => SpotProvider(repo)),
          ],
          child: MaterialApp(
            home: CreateSpotReviewScreen(
              args: CreateSpotReviewArgs(
                placeName: 'Missing Coords',
                caption: 'Test caption',
                photoBytes: samplePngBytes,
                photoFileName: 'spot.png',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Publish spot'));
      await tester.tap(find.text('Publish spot'));
      await tester.pumpAndSettle();
      expect(
        find.text('Select a location on the map before publishing.'),
        findsOneWidget,
      );
      expect(repo.uploadCount, 0);
      expect(repo.createCount, 0);

      // 2. Database failure after upload deletes the uploaded photo
      repo.failCreate = true;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<AuthRepository>.value(value: authRepo),
            ChangeNotifierProvider(create: (_) => AuthProvider(authRepo)),
            Provider<SpotRepository>.value(value: repo),
            ChangeNotifierProvider(create: (_) => SpotProvider(repo)),
          ],
          child: MaterialApp(
            home: CreateSpotReviewScreen(
              args: CreateSpotReviewArgs(
                placeName: 'Nile View',
                caption: 'Great spot',
                coordinates: const LatLng(30.0444, 31.2357),
                photoBytes: samplePngBytes,
                photoFileName: 'spot.png',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Publish spot'));
      await tester.tap(find.text('Publish spot'));
      await tester.pumpAndSettle();
      expect(repo.uploadCount, 1);
      expect(repo.deletePhotoCount, 1);
      expect(
        find.text(
          'Could not publish your spot. Check your connection and try again.',
        ),
        findsOneWidget,
      );

      // 3. Double-tap while in flight only publishes once
      repo.failCreate = false;
      repo.upload = Completer<String>();
      repo.createCompleter = Completer<Spot>();
      await tester.tap(find.byType(AppSubmitButton));
      await tester.pump();
      await tester.tap(find.byType(AppSubmitButton));
      await tester.pump();
      expect(repo.uploadCount, 2);
      expect(find.text('Uploading photo…'), findsOneWidget);
      expect(find.text('Spot published!'), findsNothing);
      repo.upload!.complete('fixture.jpg');
      await tester.pump();
      expect(find.text('Publishing spot…'), findsOneWidget);
      expect(find.text('Spot published!'), findsNothing);
      repo.createCompleter!.complete(
        Spot(
          id: 'created-1',
          author: (await authRepo.currentProfile())!,
          placeName: 'Nile View',
          caption: 'Great spot',
          createdAt: DateTime.now().toUtc(),
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.createCount, 2);
    },
  );

  testWidgets('a spot without a place name publishes with none', (
    tester,
  ) async {
    final repo = _TrackingSpotRepository();
    final authRepo = MockAuthRepository();
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider(authRepo)),
          Provider<SpotRepository>.value(value: repo),
          ChangeNotifierProvider(create: (_) => SpotProvider(repo)),
        ],
        child: MaterialApp(
          onGenerateRoute: AppRouter.onGenerateRoute,
          home: CreateSpotDetailsScreen(
            pickImage: (_) async => XFile.fromData(
              samplePngBytes,
              name: 'spot.png',
              mimeType: 'image/png',
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Take Photo'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Caption'),
      'A bench by the river',
    );
    await tester.pump();
    await tester.tap(find.text('Preview spot'));
    await tester.pumpAndSettle();
    final review = tester.widget<CreateSpotReviewScreen>(
      find.byType(CreateSpotReviewScreen),
    );
    expect(review.args.placeName, isEmpty);

    await tester.pumpWidget(
      MultiProvider(
        key: UniqueKey(),
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider(authRepo)),
          Provider<SpotRepository>.value(value: repo),
          ChangeNotifierProvider(create: (_) => SpotProvider(repo)),
        ],
        child: MaterialApp(
          home: CreateSpotReviewScreen(
            args: CreateSpotReviewArgs(
              placeName: '  ',
              caption: 'A bench by the river',
              coordinates: const LatLng(30.0444, 31.2357),
              photoBytes: samplePngBytes,
              photoFileName: 'spot.png',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publish spot'));
    await tester.pumpAndSettle();
    expect(repo.createCount, 1);
    // The database rejects a blank name but accepts null.
    expect(repo.lastCreated!.placeName, isNull);
  });

  testWidgets('publishing without a loaded profile stops before upload', (
    tester,
  ) async {
    final repo = _TrackingSpotRepository();
    final authRepo = _NoProfileAuthRepository();
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AuthRepository>.value(value: authRepo),
          ChangeNotifierProvider(create: (_) => AuthProvider(authRepo)),
          Provider<SpotRepository>.value(value: repo),
          ChangeNotifierProvider(create: (_) => SpotProvider(repo)),
        ],
        child: MaterialApp(
          home: CreateSpotReviewScreen(
            args: CreateSpotReviewArgs(
              placeName: 'Nile View',
              caption: 'Great spot',
              coordinates: const LatLng(30.0444, 31.2357),
              photoBytes: samplePngBytes,
              photoFileName: 'spot.png',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Publish spot'));
    await tester.tap(find.text('Publish spot'));
    await tester.pumpAndSettle();

    expect(find.text(AuthErrorMessages.missingProfile), findsOneWidget);
    expect(repo.uploadCount, 0);
    expect(repo.createCount, 0);
  });

  testWidgets('composer sends selected tags and replacement budget to review', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(MockAuthRepository()),
        child: MaterialApp(
          onGenerateRoute: AppRouter.onGenerateRoute,
          home: CreateSpotDetailsScreen(
            pickImage: (_) async => XFile.fromData(
              samplePngBytes,
              name: 'spot.png',
              mimeType: 'image/png',
            ),
          ),
        ),
      ),
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Place name (optional)'),
      '  Garden  ',
    );
    final caption = find.widgetWithText(TextFormField, 'Caption');
    await tester.enterText(caption, 'x' * 281);
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Preview spot'),
          )
          .onPressed,
      isNull,
    );
    await tester.enterText(caption, '  A shady bench  ');
    await tester.pump();
    for (final label in [
      'Choose from Gallery',
      'Peaceful',
      'Quiet',
      'Peaceful',
      'Free',
      'Under 100 EGP',
      'Preview spot',
    ]) {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(find.byType(CreateSpotReviewScreen), findsOneWidget);
    expect(find.text('A shady bench'), findsWidgets);
    expect(find.text('#Quiet'), findsOneWidget);
    expect(find.text('#Peaceful'), findsNothing);
    expect(find.text('Budget: Under 100 EGP'), findsOneWidget);
  });

  testWidgets('composer stores vocabulary values and shows their labels', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _TrackingSpotRepository();
    final authRepo = MockAuthRepository();
    await authRepo.signIn(email: 'outspot@example.com', password: 'password');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AuthRepository>.value(value: authRepo),
          ChangeNotifierProvider(create: (_) => AuthProvider(authRepo)),
          Provider<SpotRepository>.value(value: repo),
          ChangeNotifierProvider(create: (_) => SpotProvider(repo)),
        ],
        child: MaterialApp(
          home: CreateSpotReviewScreen(
            args: CreateSpotReviewArgs(
              placeName: 'Nile View',
              caption: 'Great spot',
              coordinates: const LatLng(30.0444, 31.2357),
              photoBytes: samplePngBytes,
              photoFileName: 'spot.png',
              tags: const ['good_for_studying', 'quiet'],
              budget: 'under_100_egp',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('#Good for studying'), findsOneWidget);
    expect(find.text('Budget: Under 100 EGP'), findsOneWidget);

    repo.loseResponse = true;
    await tester.ensureVisible(find.text('Publish spot'));
    await tester.tap(find.text('Publish spot'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Could not confirm publication'),
      findsOneWidget,
    );
    expect(find.text('Spot published!'), findsNothing);
    expect(repo.deletePhotoCount, 0);
    final draft = repo.lastCreated!;
    repo.loseResponse = false;
    await tester.ensureVisible(find.text('Publish spot'));
    await tester.tap(find.text('Publish spot'));
    await tester.pumpAndSettle();

    expect(find.text('Spot published!'), findsOneWidget);
    final created = repo.lastCreated!;
    expect(repo.uploadCount, 1);
    expect(created.id, draft.id);
    expect(created.photoReference, draft.photoReference);
    expect(created.tags, ['good_for_studying', 'quiet']);
    expect(created.budgetLabel, 'under_100_egp');
  });
}

class _TrackingSpotRepository extends MockSpotRepository {
  Completer<String>? upload;
  int uploadCount = 0;
  int deletePhotoCount = 0;
  int createCount = 0;
  bool failCreate = false;
  bool loseResponse = false;
  Completer<Spot>? createCompleter;
  Spot? lastCreated;

  @override
  Future<String> uploadSpotPhoto({
    required Uint8List bytes,
    required String fileName,
  }) async {
    uploadCount++;
    if (upload != null) return upload!.future;
    return super.uploadSpotPhoto(bytes: bytes, fileName: fileName);
  }

  @override
  Future<void> deleteSpotPhoto(String photoUrl) async {
    deletePhotoCount++;
  }

  @override
  Future<Spot> createSpot(Spot spot) async {
    createCount++;
    lastCreated = spot;
    if (loseResponse) throw const PublishUnconfirmed();
    if (failCreate) throw StateError('db error');
    if (createCompleter != null) return createCompleter!.future;
    return super.createSpot(spot);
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
