import 'dart:typed_data';

import '../../models/profile.dart';

class AuthResult {
  const AuthResult({this.profile, this.emailConfirmationRequired = false});

  final Profile? profile;
  final bool emailConfirmationRequired;
}

class UsernameTakenException implements Exception {
  const UsernameTakenException();
}

abstract class AuthRepository {
  bool get requiresAuthentication;

  bool get hasSession;

  Stream<Profile?> get authStateChanges;

  Future<Profile?> currentProfile();

  Future<AuthResult> signUp({
    required String displayName,
    required String username,
    required String email,
    required String password,
  });

  Future<Profile> signIn({required String email, required String password});

  Future<Profile> updateProfile(Profile profile);

  /// Stores a profile photo for the signed-in user and returns its public URL.
  Future<String> uploadAvatar({
    required Uint8List bytes,
    required String fileName,
  });

  /// Removes a photo returned by [uploadAvatar]. Other URLs are ignored.
  Future<void> deleteAvatar(String avatarUrl);

  Future<void> signOut();
}
