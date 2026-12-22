import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:outspot/core/navigation/app_router.dart';
import 'package:outspot/data/repositories/auth_provider.dart';
import 'package:outspot/data/repositories/auth_repository.dart';
import 'package:outspot/data/repositories/mock_auth_repository.dart';
import 'package:outspot/data/repositories/mock_spot_repository.dart';
import 'package:outspot/data/repositories/spot_provider.dart';
import 'package:outspot/data/repositories/spot_repository.dart';
import 'package:outspot/features/profile/screens/edit_profile_screen.dart';
import 'package:outspot/features/profile/screens/profile_screen.dart';
import 'package:outspot/features/profile/widgets/profile_avatar.dart';
import 'package:outspot/models/profile.dart';
import 'package:provider/provider.dart';

import 'fixtures/photo.dart';

const _oldUrl = 'https://example.test/avatars/old.jpg';

class _Avatars extends MockAuthRepository {
  final stored = <String>{_oldUrl};
  bool failUpload = false;
  bool failSave = false;
  bool loseResponse = false;
  bool failRead = false;
  int uploads = 0;
  Profile? _row = const Profile(
    id: 'me',
    username: 'maya_h',
    displayName: 'Maya',
    avatarUrl: _oldUrl,
  );

  @override
  bool get hasSession => _row != null;

  @override
  Future<Profile?> currentProfile() async {
    if (failRead) throw StateError('offline');
    return _row;
  }

  @override
  Future<String> uploadAvatar({
    required Uint8List bytes,
    required String fileName,
  }) async {
    if (failUpload) throw StateError('offline');
    final url = 'https://example.test/avatars/new-${++uploads}.jpg';
    stored.add(url);
    return url;
  }

  @override
  Future<void> deleteAvatar(String avatarUrl) async => stored.remove(avatarUrl);

  @override
  Future<Profile> updateProfile(Profile profile) async {
    if (failSave) throw StateError('offline');
    _row = profile;
    if (loseResponse) throw StateError('response lost');
    return profile;
  }
}

void main() {
  late _Avatars repository;
  late Future<XFile?> Function() pick;

  setUp(() {
    repository = _Avatars();
    pick = () async => XFile.fromData(samplePngBytes, name: 'me.png');
    EditProfileScreen.debugPickImage = (_) => pick();
    addTearDown(() => EditProfileScreen.debugPickImage = null);
  });

  Future<AuthProvider> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = AuthProvider(repository);
    addTearDown(auth.dispose);
    final spots = MockSpotRepository();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AuthRepository>.value(value: repository),
          ChangeNotifierProvider.value(value: auth),
          Provider<SpotRepository>.value(value: spots),
          ChangeNotifierProvider(create: (_) => SpotProvider(spots)),
        ],
        child: const MaterialApp(
          onGenerateRoute: AppRouter.onGenerateRoute,
          home: Scaffold(body: ProfileScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit profile'));
    await tester.pumpAndSettle();
    return auth;
  }

  Future<void> choose(WidgetTester tester) async {
    await tester.tap(find.text('Change photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from gallery'));
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
  }

  bool saveEnabled(WidgetTester tester) =>
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Save changes'),
          )
          .onPressed !=
      null;

  testWidgets('a new photo uploads on save and replaces the old file', (
    tester,
  ) async {
    final auth = await open(tester);
    await choose(tester);
    expect(repository.uploads, 0, reason: 'nothing is stored before saving');
    expect(
      tester.widget<ProfileAvatar>(find.byType(ProfileAvatar)).photo,
      isNotNull,
    );

    await save(tester);
    expect(find.text('Profile updated'), findsOneWidget);
    expect(auth.profile?.avatarUrl, contains('new-1'));
    expect(auth.profile?.displayName, 'Maya');
    expect(repository.stored, {auth.profile!.avatarUrl});
  });

  testWidgets('cancelling the sheet or the picker changes nothing', (
    tester,
  ) async {
    pick = () async => null;
    final auth = await open(tester);
    await tester.tap(find.text('Change photo'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(400, 20));
    await tester.pumpAndSettle();
    expect(saveEnabled(tester), isFalse);

    await choose(tester);
    expect(saveEnabled(tester), isFalse);
    expect(auth.profile?.avatarUrl, _oldUrl);
    expect(repository.uploads, 0);
  });

  testWidgets('denied access explains itself and offers Settings', (
    tester,
  ) async {
    pick = () async => throw PlatformException(code: 'camera_access_denied');
    await open(tester);
    await choose(tester);
    expect(find.textContaining('access denied'), findsOneWidget);
    expect(find.text('Open settings'), findsOneWidget);
    expect(saveEnabled(tester), isFalse);
  });

  testWidgets('a failed upload keeps the form, then a retry succeeds', (
    tester,
  ) async {
    repository.failUpload = true;
    final auth = await open(tester);
    await choose(tester);
    await save(tester);
    expect(find.textContaining('Could not update profile.'), findsOneWidget);
    expect(auth.profile?.avatarUrl, _oldUrl);
    expect(repository.stored, {_oldUrl});

    repository.failUpload = false;
    await save(tester);
    expect(find.text('Profile updated'), findsOneWidget);
  });

  testWidgets('a failed save removes the upload and keeps the old photo', (
    tester,
  ) async {
    repository.failSave = true;
    final auth = await open(tester);
    await choose(tester);
    await save(tester);
    expect(find.textContaining('Could not update profile.'), findsOneWidget);
    expect(repository.uploads, 1);
    expect(repository.stored, {_oldUrl});
    expect(auth.profile?.avatarUrl, _oldUrl);
  });

  testWidgets('a save that only lost its response keeps the new photo', (
    tester,
  ) async {
    repository.loseResponse = true;
    final auth = await open(tester);
    await choose(tester);
    await save(tester);
    expect(find.text('Profile updated'), findsOneWidget);
    expect(repository.stored, {auth.profile!.avatarUrl});
    expect(auth.profile?.avatarUrl, contains('new-1'));
  });

  testWidgets('an upload is kept when the save result is unknown', (
    tester,
  ) async {
    await open(tester);
    await choose(tester);
    repository
      ..loseResponse = true
      ..failRead = true;
    await save(tester);
    expect(find.textContaining('Could not update profile.'), findsOneWidget);
    expect(repository.stored, hasLength(2));
  });

  testWidgets('removing the photo deletes its file after saving', (
    tester,
  ) async {
    final auth = await open(tester);
    await tester.tap(find.text('Remove photo'));
    await tester.pump();
    expect(repository.stored, {_oldUrl});
    await save(tester);
    expect(auth.profile?.avatarUrl, isNull);
    expect(repository.stored, isEmpty);
  });

  testWidgets('author avatars use the live photo for the user\'s own posts', (
    tester,
  ) async {
    final auth = AuthProvider(repository);
    addTearDown(auth.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: auth,
        child: const MaterialApp(
          home: Row(
            children: [
              AuthorAvatar(
                author: Profile(id: 'me', username: 'maya_h'),
                radius: 13,
              ),
              AuthorAvatar(
                author: Profile(id: 'other', username: 'zed'),
                radius: 13,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final avatars = tester
        .widgetList<CircleAvatar>(find.byType(CircleAvatar))
        .toList();
    expect(avatars.first.foregroundImage, isNotNull);
    expect(avatars.last.foregroundImage, isNull);
    expect(find.text('Z'), findsOneWidget);
  });
}
