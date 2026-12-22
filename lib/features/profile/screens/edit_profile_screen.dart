import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/photos/photo_picker.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_page_padding.dart';
import '../../../core/widgets/app_state_widgets.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/permission_settings.dart';
import '../../../data/repositories/auth_error_messages.dart';
import '../../../data/repositories/auth_provider.dart';
import '../../../models/profile.dart';
import '../../auth/auth_validators.dart';
import '../widgets/profile_avatar.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.profile});

  final Profile profile;

  @visibleForTesting
  static PickImage? debugPickImage;

  static const maxBioLength = 160;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _displayNameController = TextEditingController(
    text: widget.profile.displayName ?? '',
  );
  late final _usernameController = TextEditingController(
    text: widget.profile.username,
  );
  late final _bioController = TextEditingController(
    text: widget.profile.bio ?? '',
  );
  late String? _avatarUrl = widget.profile.avatarUrl;
  PickedPhoto? _photo;
  bool _isPickingPhoto = false;
  PhotoPickException? _photoError;
  bool _isSaving = false;
  String? _saveError;

  @override
  void dispose() {
    _displayNameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  bool get _hasChanges =>
      _displayNameController.text.trim() !=
          (widget.profile.displayName ?? '') ||
      _usernameController.text.trim() != widget.profile.username ||
      _bioController.text.trim() != (widget.profile.bio ?? '') ||
      _photo != null ||
      _avatarUrl != widget.profile.avatarUrl;

  @override
  Widget build(BuildContext context) {
    final hasAvatar = _photo != null || (_avatarUrl ?? '').isNotEmpty;
    final canEditPhoto = !_isSaving && !_isPickingPhoto;

    return PopScope(
      canPop: !_isSaving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Edit profile')),
        body: AppPagePadding(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: ProfileAvatar(
                          profile: Profile(
                            id: widget.profile.id,
                            username: widget.profile.username,
                            avatarUrl: _avatarUrl,
                          ),
                          photo: _photo?.bytes,
                          onPhotoError: _rejectUnreadablePhoto,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        alignment: WrapAlignment.center,
                        children: [
                          TextButton.icon(
                            onPressed: canEditPhoto ? _changePhoto : null,
                            icon: const Icon(Icons.photo_camera_outlined),
                            label: const Text('Change photo'),
                          ),
                          if (hasAvatar)
                            TextButton(
                              onPressed: canEditPhoto ? _removePhoto : null,
                              child: const Text('Remove photo'),
                            ),
                        ],
                      ),
                      if (_photoError != null) ...[
                        AppInlineValidationMessage(
                          message: _photoError!.message,
                        ),
                        if (_photoError!.openSettings)
                          TextButton(
                            onPressed: () => openPermissionSettings(context),
                            child: const Text('Open settings'),
                          ),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      AppTextField(
                        label: 'Display name',
                        controller: _displayNameController,
                        textInputAction: TextInputAction.next,
                        validator: AuthValidators.name,
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppTextField(
                        label: 'Username',
                        controller: _usernameController,
                        textInputAction: TextInputAction.next,
                        validator: AuthValidators.username,
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppTextField(
                        label: 'Bio',
                        hintText: 'Tell people what kind of places you share',
                        controller: _bioController,
                        maxLines: 4,
                        validator: _validateBio,
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          '${_bioController.text.trim().length}'
                          '/${EditProfileScreen.maxBioLength}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppSubmitButton(
                        label: 'Save changes',
                        enabled: _hasChanges && !_isPickingPhoto,
                        isSubmitting: _isSaving,
                        onPressed: _save,
                      ),
                      if (_saveError != null) ...[
                        const SizedBox(height: AppSpacing.xs),
                        AppInlineValidationMessage(message: _saveError!),
                      ],
                      const SizedBox(height: AppSpacing.sm),
                      AppButton(
                        label: 'Cancel',
                        style: AppButtonStyle.secondary,
                        onPressed: _isSaving
                            ? null
                            : () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String? _validateBio(String? value) =>
      (value?.trim().length ?? 0) > EditProfileScreen.maxBioLength
      ? 'Keep your bio under ${EditProfileScreen.maxBioLength} characters'
      : null;

  /// Saves before leaving, so a failed update keeps the form and its edits
  /// on screen for a retry. Pops the saved [Profile] on success.
  Future<void> _save() async {
    if (_isSaving || !validateAndReveal(_formKey.currentState!)) return;
    final bio = _bioController.text.trim();
    final edited = Profile(
      id: widget.profile.id,
      username: _usernameController.text.trim(),
      displayName: _displayNameController.text.trim(),
      avatarUrl: _avatarUrl,
      bio: bio.isEmpty ? null : bio,
      joinedAt: widget.profile.joinedAt,
    );
    setState(() {
      _isSaving = true;
      _saveError = null;
    });
    try {
      final saved = await context.read<AuthProvider>().updateProfile(
        edited,
        photo: _photo,
      );
      if (mounted) Navigator.pop(context, saved);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _saveError =
            'Could not update profile. ${AuthErrorMessages.forError(error)}';
      });
    }
  }

  Future<void> _changePhoto() async {
    FocusScope.of(context).unfocus();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take photo'),
              onTap: () => Navigator.pop(sheet, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(sheet, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    setState(() {
      _isPickingPhoto = true;
      _photoError = null;
    });
    try {
      final photo = await pickPhoto(
        source,
        maxWidth: 512,
        maxMegabytes: 5,
        pickImage: EditProfileScreen.debugPickImage,
      );
      if (mounted && photo != null) setState(() => _photo = photo);
    } on PhotoPickException catch (error) {
      if (mounted) setState(() => _photoError = error);
    } finally {
      if (mounted) setState(() => _isPickingPhoto = false);
    }
  }

  void _removePhoto() => setState(() {
    _photo = null;
    _avatarUrl = null;
    _photoError = null;
  });

  void _rejectUnreadablePhoto() {
    if (!mounted) return;
    setState(() {
      _photo = null;
      _photoError = const PhotoPickException(
        'Could not display the photo. Choose another image.',
      );
    });
  }
}
