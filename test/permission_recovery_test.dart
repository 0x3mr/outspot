import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:outspot/core/navigation/app_routes.dart';
import 'package:outspot/features/create_spot/screens/create_spot_details_screen.dart';
import 'package:outspot/features/create_spot/screens/create_spot_location_screen.dart';
import 'package:outspot/features/create_spot/screens/create_spot_review_screen.dart';

import 'fixtures/photo.dart';

class _Location extends GeolocatorPlatform {
  bool enabled = true;
  LocationPermission permission = LocationPermission.denied;
  int checks = 0;
  int requests = 0;
  int fixes = 0;
  int appSettings = 0;
  int serviceSettings = 0;

  @override
  Future<bool> isLocationServiceEnabled() async {
    checks++;
    return enabled;
  }

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async {
    requests++;
    return permission;
  }

  @override
  Future<bool> openAppSettings() async {
    appSettings++;
    return true;
  }

  @override
  Future<bool> openLocationSettings() async {
    serviceSettings++;
    return true;
  }

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    fixes++;
    return Position(
      latitude: 31,
      longitude: 29,
      timestamp: DateTime.utc(2026),
      accuracy: 5,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
  }
}

void main() {
  late _Location location;
  setUp(() {
    final previous = GeolocatorPlatform.instance;
    location = _Location();
    GeolocatorPlatform.instance = location;
    addTearDown(() => GeolocatorPlatform.instance = previous);
  });

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  final locate = find.byTooltip('Center on my location');

  testWidgets(
    'location is opt-in and denied GPS still allows dragging and confirming a pin',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      LatLng? confirmed;
      const start = LatLng(30, 31);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.6)),
            child: child!,
          ),
          home: const CreateSpotLocationScreen(initialLocation: start),
          routes: {
            AppRoutes.createSpotDetails: (context) {
              confirmed = ModalRoute.of(context)!.settings.arguments! as LatLng;
              return const CreateSpotDetailsScreen();
            },
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(location.checks, 0);
      expect(find.textContaining('center the map with GPS'), findsOneWidget);
      await tap(tester, locate);
      expect(location.requests, 1);
      expect(location.fixes, 0);
      expect(find.textContaining('Location denied'), findsOneWidget);
      await tester.ensureVisible(find.byType(FlutterMap));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(FlutterMap), const Offset(65, 0));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Confirm location'));
      expect(confirmed, isNotNull);
      expect(confirmed!.longitude, isNot(start.longitude));
      expect(find.byType(CreateSpotDetailsScreen), findsOneWidget);
      expect(location.fixes, 0);
    },
  );

  for (final disabled in [true, false]) {
    testWidgets(
      'settings recovery without automatic prompts, services off=$disabled',
      (tester) async {
        location.enabled = !disabled;
        location.permission = LocationPermission.deniedForever;
        await tester.pumpWidget(
          const MaterialApp(home: CreateSpotLocationScreen()),
        );
        await tap(tester, locate);
        expect(
          find.textContaining(
            disabled ? 'services are off' : 'Location blocked',
          ),
          findsOneWidget,
        );
        expect(location.requests, 0);
        await tap(tester, find.text('Settings'));
        expect(location.serviceSettings, disabled ? 1 : 0);
        expect(location.appSettings, disabled ? 0 : 1);
        location.enabled = true;
        location.permission = LocationPermission.whileInUse;
        expect(location.fixes, 0);
        await tap(tester, locate);
        expect(location.fixes, 1);
        expect(find.text('31.0000°, 29.0000°'), findsOneWidget);
      },
    );
  }

  testWidgets(
    'camera denial, settings and cancelled replacement preserve the whole draft',
    (tester) async {
      CreateSpotReviewArgs? review;
      int picks = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: CreateSpotDetailsScreen(
            pickImage: (source) async {
              picks++;
              if (picks == 1) {
                expect(source, ImageSource.camera);
                throw PlatformException(code: 'camera_access_denied');
              }
              if (picks == 2) {
                expect(source, ImageSource.gallery);
                return XFile.fromData(
                  samplePngBytes,
                  name: 'garden.png',
                  mimeType: 'image/png',
                );
              }
              return null;
            },
          ),
          routes: {
            AppRoutes.createSpotReview: (context) {
              review =
                  ModalRoute.of(context)!.settings.arguments!
                      as CreateSpotReviewArgs;
              return CreateSpotReviewScreen(args: review!);
            },
          },
        ),
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Place name (optional)'),
        'Garden',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Caption'),
        'A quiet bench',
      );
      await tester.pumpAndSettle();
      for (final label in ['Quiet', 'Free', 'Take Photo']) {
        await tap(tester, find.text(label));
      }
      expect(find.textContaining('Camera access denied'), findsOneWidget);
      await tap(tester, find.text('Open settings'));
      expect(location.appSettings, 1);
      await tap(tester, find.text('Choose from Gallery'));
      expect(find.textContaining('Camera access denied'), findsNothing);
      await tap(tester, find.text('Retake'));
      await tap(tester, find.text('Replace'));
      expect(picks, 4);
      await tap(tester, find.text('Preview spot'));
      expect(review!.photoBytes, samplePngBytes);
      expect(review!.placeName, 'Garden');
      expect(review!.caption, 'A quiet bench');
      expect(review!.tags, ['quiet']);
      expect(review!.budget, 'free');
    },
  );
}
