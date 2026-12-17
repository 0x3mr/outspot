import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_repository.dart';

class AuthErrorMessages {
  /// Shown when a backend session exists but its profile row could not be
  /// loaded, so a post would have no author.
  static const missingProfile =
      'Your profile could not be loaded. Sign out and sign in again, then retry.';

  AuthErrorMessages._();

  static String forError(Object error) {
    if (error is UsernameTakenException ||
        error is PostgrestException && error.code == '23505') {
      return 'That username is already in use. Choose another one.';
    }
    if (error is AuthException) {
      return switch (error.code) {
        'email_provider_disabled' =>
          'Email sign-in and registration are unavailable. Contact the Outspot team.',
        'signup_disabled' =>
          'Registration is closed. Sign in with an existing account.',
        'invalid_credentials' => 'Email or password is incorrect.',
        'email_not_confirmed' => 'Confirm your email address, then sign in.',
        'user_already_exists' || 'email_exists' =>
          'An account already uses this email. Sign in instead.',
        'weak_password' => 'Choose a stronger password and try again.',
        'over_email_send_rate_limit' =>
          'Too many attempts. Wait a little, then try again.',
        _ =>
          'Authentication could not be completed. Check your connection and try again.',
      };
    }
    return 'The request could not be completed. Check your connection and try again.';
  }
}
