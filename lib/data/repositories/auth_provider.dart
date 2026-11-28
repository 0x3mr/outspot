import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/profile.dart';
import 'auth_repository.dart';
import 'auth_error_messages.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider(this._repository) {
    _authSubscription = _repository.authStateChanges.listen(
      _setProfile,
      onError: (Object error) {
        _error = AuthErrorMessages.forError(error);
        notifyListeners();
      },
    );
    unawaited(loadCurrentProfile());
  }

  final AuthRepository _repository;
  StreamSubscription<Profile?>? _authSubscription;
  Profile? _profile;
  String? _error;
  bool _isLoading = false;

  Profile? get profile => _profile;
  String? get error => _error;
  bool get isLoading => _isLoading;
  bool get hasSession => _repository.hasSession;
  bool get canPerformProtectedActions =>
      !_repository.requiresAuthentication || hasSession;

  Future<void> loadCurrentProfile() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _setProfile(await _repository.currentProfile(), notify: false);
    } catch (error) {
      _error = AuthErrorMessages.forError(error);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<AuthResult> signUp({
    required String displayName,
    required String username,
    required String email,
    required String password,
  }) async {
    final result = await _repository.signUp(
      displayName: displayName,
      username: username,
      email: email,
      password: password,
    );
    if (result.profile != null) _setProfile(result.profile);
    return result;
  }

  Future<Profile> signIn({
    required String email,
    required String password,
  }) async {
    final profile = await _repository.signIn(email: email, password: password);
    _setProfile(profile);
    return profile;
  }

  Future<Profile> updateProfile(Profile profile) async {
    final updated = await _repository.updateProfile(profile);
    _setProfile(updated);
    return updated;
  }

  Future<void> signOut() async {
    await _repository.signOut();
    _setProfile(null);
  }

  void _setProfile(Profile? profile, {bool notify = true}) {
    _profile = profile;
    _error = null;
    if (notify) notifyListeners();
  }

  @override
  void dispose() {
    unawaited(_authSubscription?.cancel());
    super.dispose();
  }
}
