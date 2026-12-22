import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/photos/photo_picker.dart';
import '../../models/profile.dart';
import '../fixtures/sample_data.dart';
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
  bool get requiresAuthentication => _repository.requiresAuthentication;

  /// The author for new posts and comments. Only the local preview falls back
  /// to the sample profile; with a backend this is null until the signed-in
  /// profile has loaded.
  Profile? get author =>
      _profile ?? (_repository.requiresAuthentication ? null : sampleProfile);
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

  /// Saves [profile]. A new [photo] is uploaded first and replaces its
  /// `avatarUrl`; whichever photo ends up unused is removed from storage.
  Future<Profile> updateProfile(Profile profile, {PickedPhoto? photo}) async {
    final previousUrl = _profile?.avatarUrl;
    String? uploadedUrl;
    if (photo != null) {
      uploadedUrl = await _repository.uploadAvatar(
        bytes: photo.bytes,
        fileName: photo.name,
      );
      profile = profile.withAvatar(uploadedUrl);
    }
    Profile updated;
    try {
      updated = await _repository.updateProfile(profile);
    } catch (_) {
      if (uploadedUrl == null) rethrow;
      final saved = await _savedWithAvatar(uploadedUrl);
      if (saved == null) {
        await _discardAvatar(uploadedUrl);
        rethrow;
      }
      updated = saved;
    }
    _setProfile(updated);
    if (previousUrl != null && previousUrl != updated.avatarUrl) {
      await _discardAvatar(previousUrl);
    }
    return updated;
  }

  /// A failed save may only have lost its response. Upload URLs are unique, so
  /// finding [url] on the stored profile proves that the save went through.
  Future<Profile?> _savedWithAvatar(String url) async {
    try {
      final stored = await _repository.currentProfile();
      return stored?.avatarUrl == url ? stored : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _discardAvatar(String url) async {
    try {
      await _repository.deleteAvatar(url);
    } catch (_) {
      // Best-effort cleanup; the profile row no longer refers to this file.
    }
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
