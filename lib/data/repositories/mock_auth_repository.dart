import 'dart:typed_data';

import '../../data/fixtures/sample_data.dart';
import '../../models/profile.dart';
import 'auth_repository.dart';

/// In-memory auth for local UI preview when no Supabase endpoint is configured.
class MockAuthRepository implements AuthRepository {
  Profile? _profile;

  @override
  bool get requiresAuthentication => false;

  @override
  bool get hasSession => _profile != null;

  @override
  Stream<Profile?> get authStateChanges => const Stream<Profile?>.empty();

  @override
  Future<Profile?> currentProfile() async => _profile;

  @override
  Future<AuthResult> signUp({
    required String displayName,
    required String username,
    required String email,
    required String password,
  }) async {
    _profile = Profile(
      id: 'preview-${email.toLowerCase()}',
      username: username,
      displayName: displayName,
      joinedAt: DateTime.now().toUtc(),
    );
    return AuthResult(profile: _profile);
  }

  @override
  Future<Profile> signIn({
    required String email,
    required String password,
  }) async {
    _profile ??= email.toLowerCase() == 'outspot@example.com'
        ? sampleProfile
        : Profile(
            id: 'preview-${email.toLowerCase()}',
            username: _usernameFromEmail(email),
            displayName: email.split('@').first,
          );
    return _profile!;
  }

  @override
  Future<Profile> updateProfile(Profile profile) async {
    _profile = profile;
    return profile;
  }

  @override
  Future<String> uploadAvatar({
    required Uint8List bytes,
    required String fileName,
  }) async =>
      'https://mock.outspot.local/avatars/'
      '${DateTime.now().microsecondsSinceEpoch}_$fileName';

  @override
  Future<void> deleteAvatar(String avatarUrl) async {}

  @override
  Future<void> signOut() async {
    _profile = null;
  }

  String _usernameFromEmail(String email) {
    final localPart = email.split('@').first.toLowerCase();
    final username = localPart.replaceAll(RegExp('[^a-z0-9_]'), '_');
    if (username.length < 3) return 'explorer';
    return username.length > 20 ? username.substring(0, 20) : username;
  }
}
