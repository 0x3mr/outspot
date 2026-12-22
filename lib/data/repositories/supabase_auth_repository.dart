import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/supabase_config.dart';
import '../../models/profile.dart';
import 'auth_repository.dart';
import 'image_storage.dart';

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client);

  final SupabaseClient _client;
  late final _avatars = ImageStorage(
    _client,
    bucket: 'avatars',
    maxMegabytes: 5,
  );

  @override
  bool get requiresAuthentication => true;

  @override
  bool get hasSession => _client.auth.currentSession != null;

  @override
  Stream<Profile?> get authStateChanges =>
      _client.auth.onAuthStateChange.asyncMap(
        (state) => state.session == null
            ? null
            : _loadOrCreateProfile(state.session!.user),
      );

  @override
  Future<Profile?> currentProfile() async {
    final user = _client.auth.currentUser;
    return user == null ? null : _loadOrCreateProfile(user);
  }

  @override
  Future<AuthResult> signUp({
    required String displayName,
    required String username,
    required String email,
    required String password,
  }) async {
    if (await _usernameTaken(username.trim())) {
      throw const UsernameTakenException();
    }

    final response = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'display_name': displayName.trim(), 'username': username.trim()},
      emailRedirectTo: SupabaseConfig.authRedirectUrl,
    );
    final session = response.session;
    if (session == null) {
      return const AuthResult(emailConfirmationRequired: true);
    }
    return AuthResult(profile: await _loadOrCreateProfile(response.user!));
  }

  @override
  Future<Profile> signIn({
    required String email,
    required String password,
  }) async {
    final response = await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    return _loadOrCreateProfile(response.user!);
  }

  @override
  Future<Profile> updateProfile(Profile profile) async {
    final row = await _client
        .from('profiles')
        .update({
          'username': profile.username,
          'display_name': profile.displayName,
          'avatar_url': profile.avatarUrl,
          'bio': profile.bio,
        })
        .eq('id', profile.id)
        .select()
        .single();
    return Profile.fromMap(row);
  }

  @override
  Future<String> uploadAvatar({
    required Uint8List bytes,
    required String fileName,
  }) => _avatars.upload(bytes: bytes, fileName: fileName);

  @override
  Future<void> deleteAvatar(String avatarUrl) => _avatars.delete(avatarUrl);

  @override
  Future<void> signOut() => _client.auth.signOut();

  Future<Profile> _loadOrCreateProfile(User user) async {
    final existing = await _client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();
    if (existing != null) return Profile.fromMap(existing);

    final metadata = user.userMetadata ?? const <String, dynamic>{};
    final requestedUsername = metadata['username'] as String?;
    final username =
        requestedUsername != null &&
            RegExp(r'^[A-Za-z0-9_]{3,20}$').hasMatch(requestedUsername)
        ? requestedUsername
        : _fallbackUsername(user.id);
    final profileUsername = await _usernameTaken(username)
        ? _fallbackUsername(user.id)
        : username;
    await _client
        .from('profiles')
        .upsert(
          {
            'id': user.id,
            'username': profileUsername,
            'display_name': metadata['display_name'],
          },
          onConflict: 'id',
          ignoreDuplicates: true,
        );

    final row = await _client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .single();
    return Profile.fromMap(row);
  }

  Future<bool> _usernameTaken(String username) async {
    // Usernames allow underscores, which ILIKE otherwise treats as wildcards.
    final pattern = username.replaceAll('_', r'\_');
    final match = await _client
        .from('profiles')
        .select('id')
        .ilike('username', pattern)
        .maybeSingle();
    return match != null;
  }

  String _fallbackUsername(String userId) =>
      'user_${userId.replaceAll('-', '').substring(0, 8)}';
}
