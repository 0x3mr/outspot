import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/repositories/auth_provider.dart';
import '../../../models/profile.dart';

/// Every avatar decodes at this width, whatever its size on screen, so one
/// photo is downloaded and cached once for cards, comments and the profile.
const _avatarDecodeWidth = 256;

ImageProvider? _avatarImage(String? url) => url == null || url.isEmpty
    ? null
    : ResizeImage(NetworkImage(url), width: _avatarDecodeWidth);

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.profile,
    this.photo,
    this.onPhotoError,
    this.radius = 38,
  });

  final Profile profile;

  /// A picked photo that is not uploaded yet; shown instead of the saved one.
  final Uint8List? photo;
  final VoidCallback? onPhotoError;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final photo = this.photo;
    final image = photo == null
        ? _avatarImage(profile.avatarUrl)
        : ResizeImage(MemoryImage(photo), width: _avatarDecodeWidth);
    final colors = Theme.of(context).colorScheme;

    return CircleAvatar(
      radius: radius,
      backgroundColor: colors.secondaryContainer,
      foregroundImage: image,
      onForegroundImageError: image == null
          ? null
          : (_, _) {
              if (photo != null) onPhotoError?.call();
            },
      child: Icon(Icons.person, size: radius, color: colors.primary),
    );
  }
}

/// The small avatar beside a spot's or comment's author. Falls back to the
/// username's first letter.
class AuthorAvatar extends StatelessWidget {
  const AuthorAvatar({super.key, required this.author, required this.radius});

  final Profile author;
  final double radius;

  @override
  Widget build(BuildContext context) {
    // Loaded spots and comments keep the author they were fetched with. Use
    // the live profile for the user's own, so a new photo shows immediately.
    final own = context.select<AuthProvider?, Profile?>(
      (auth) => auth?.profile,
    );
    final image = _avatarImage(
      (own?.id == author.id ? own! : author).avatarUrl,
    );

    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.softLavender,
      foregroundImage: image,
      onForegroundImageError: image == null ? null : (_, _) {},
      child: Text(
        author.username.characters.first.toUpperCase(),
        style: TextStyle(
          color: AppColors.deepViolet,
          fontWeight: FontWeight.w800,
          fontSize: radius * 0.8,
        ),
      ),
    );
  }
}
