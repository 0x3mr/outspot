import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Images in one public bucket, limited to the signed-in user's own folder to
/// match the storage policies.
class ImageStorage {
  ImageStorage(
    this._client, {
    required this.bucket,
    required this.maxMegabytes,
  });

  final SupabaseClient _client;
  final String bucket;
  final int maxMegabytes;

  Future<String> upload({
    required Uint8List bytes,
    required String fileName,
  }) async {
    if (bytes.isEmpty) {
      throw StateError('Selected photo is empty.');
    }
    if (bytes.length > maxMegabytes * 1024 * 1024) {
      throw StateError('Photo must be $maxMegabytes MB or smaller.');
    }
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw StateError('Sign in to use this action.');
    final ext = _normalizedExtension(fileName);
    final contentType = switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
    final path = '$userId/${DateTime.now().microsecondsSinceEpoch}.$ext';
    await _client.storage
        .from(bucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: false),
        );
    return _client.storage.from(bucket).getPublicUrl(path);
  }

  Future<void> delete(String? url) async {
    final path = ownPath(url);
    if (path != null) await _client.storage.from(bucket).remove([path]);
  }

  /// The storage path of [url], or null unless it is this user's own image in
  /// this project's bucket.
  String? ownPath(String? url) {
    final owner = _client.auth.currentUser?.id;
    if (url == null || owner == null) return null;
    final file = url.split('/').last;
    if (!RegExp(r'^[a-zA-Z0-9_-]+[.](jpg|jpeg|png|webp)$').hasMatch(file)) {
      return null;
    }
    final path = '$owner/$file';
    return url == _client.storage.from(bucket).getPublicUrl(path) ? path : null;
  }

  String _normalizedExtension(String fileName) {
    final dot = fileName.lastIndexOf('.');
    if (dot == -1) return 'jpg';
    final ext = fileName.substring(dot + 1).toLowerCase();
    return ext == 'png' || ext == 'webp' ? ext : 'jpg';
  }
}
