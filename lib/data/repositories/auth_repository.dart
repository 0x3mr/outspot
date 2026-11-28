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

  Future<void> signOut();
}
