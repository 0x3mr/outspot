import 'dart:typed_data';

import 'package:flutter/services.dart' show PlatformException;
import 'package:image_picker/image_picker.dart';

typedef PickImage = Future<XFile?> Function(ImageSource source);

class PickedPhoto {
  const PickedPhoto({required this.bytes, required this.name});

  final Uint8List bytes;
  final String name;
}

/// A readable reason why no photo was picked. [openSettings] is set when the
/// user has to grant access in Settings first.
class PhotoPickException implements Exception {
  const PhotoPickException(this.message, {this.openSettings = false});

  final String message;
  final bool openSettings;
}

/// Picks and reads a photo. Returns null when the user cancels and throws a
/// [PhotoPickException] when the photo cannot be used.
Future<PickedPhoto?> pickPhoto(
  ImageSource source, {
  required double maxWidth,
  required int maxMegabytes,
  PickImage? pickImage,
}) async {
  try {
    final picked = pickImage != null
        ? await pickImage(source)
        : await ImagePicker().pickImage(
            source: source,
            maxWidth: maxWidth,
            imageQuality: 85,
          );
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    if (bytes.isEmpty) {
      throw const PhotoPickException('Selected photo is empty. Try another.');
    }
    if (bytes.length > maxMegabytes * 1024 * 1024) {
      throw PhotoPickException(
        'Photo is too large (max $maxMegabytes MB). Choose a smaller image.',
      );
    }
    return PickedPhoto(bytes: bytes, name: picked.name);
  } on PhotoPickException {
    rethrow;
  } on PlatformException catch (error) {
    final denied = RegExp(
      'denied|restricted|permission',
      caseSensitive: false,
    ).hasMatch(error.code);
    final camera = source == ImageSource.camera;
    throw PhotoPickException(
      denied
          ? camera
                ? 'Camera access denied. Choose a gallery photo or allow access in Settings, then retry.'
                : 'Photo access denied. Try the camera or allow access in Settings, then retry.'
          : camera
          ? 'Camera unavailable. Choose from Gallery or try again.'
          : 'Gallery unavailable. Try the camera or choose another photo.',
      openSettings: denied,
    );
  } catch (_) {
    throw const PhotoPickException(
      'Could not read the photo. Try another image or switch sources.',
    );
  }
}
