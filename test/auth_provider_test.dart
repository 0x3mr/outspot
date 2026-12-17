import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/data/repositories/auth_error_messages.dart';
import 'package:outspot/data/repositories/auth_provider.dart';
import 'package:outspot/data/repositories/auth_repository.dart';
import 'package:outspot/data/repositories/mock_auth_repository.dart';
import 'package:outspot/models/profile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test(
    'preview auth updates a profile and clears local session on sign out',
    () async {
      final auth = AuthProvider(MockAuthRepository());
      await auth.signIn(email: 'maya@outspot.app', password: 'password');
      expect(auth.hasSession, isTrue);
      expect(auth.canPerformProtectedActions, isTrue);

      await auth.updateProfile(
        Profile(id: auth.profile!.id, username: 'maya_h', displayName: 'Maya'),
      );
      expect(auth.profile?.displayName, 'Maya');

      await auth.signOut();
      expect(auth.hasSession, isFalse);
      expect(auth.profile, isNull);
      auth.dispose();
    },
  );

  test('auth errors map to user-readable text without backend diagnostics', () {
    final message = AuthErrorMessages.forError(
      const AuthException(
        'internal provider response with secret-like detail',
        code: 'invalid_credentials',
      ),
    );
    for (final code in ['email_provider_disabled', 'signup_disabled']) {
      final feedback = AuthErrorMessages.forError(
        AuthException('private detail', code: code),
      );
      expect(
        feedback,
        contains(
          code == 'signup_disabled'
              ? 'Registration is closed'
              : 'Email sign-in',
        ),
      );
      expect(feedback, isNot(contains('connection')));
      expect(feedback, isNot(contains('private detail')));
    }
    expect(message, 'Email or password is incorrect.');
    expect(message, isNot(contains('secret-like')));
    expect(
      AuthErrorMessages.forError(const UsernameTakenException()),
      contains('already in use'),
    );
  });
}
