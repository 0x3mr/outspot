import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_page_padding.dart';
import '../../../core/widgets/app_state_widgets.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../data/repositories/auth_error_messages.dart';
import '../../../data/repositories/auth_provider.dart';
import '../../../models/profile.dart';
import '../../auth/auth_validators.dart';
import '../widgets/profile_avatar.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.profile});

  final Profile profile;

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
      _avatarUrl != widget.profile.avatarUrl;

  @override
  Widget build(BuildContext context) {
    final hasAvatar = _avatarUrl != null && _avatarUrl!.isNotEmpty;

    return Scaffold(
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
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        TextButton.icon(
                          onPressed: () => _showNotice(
                            'Avatar uploads are unavailable. You can still edit your profile.',
                          ),
                          icon: const Icon(Icons.photo_camera_outlined),
                          label: const Text('Change photo'),
                        ),
                        if (hasAvatar)
                          TextButton(
                            onPressed: () => setState(() => _avatarUrl = null),
                            child: const Text('Remove photo'),
                          ),
                      ],
                    ),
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
                      enabled: _hasChanges,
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
      final saved = await context.read<AuthProvider>().updateProfile(edited);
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

  void _showNotice(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
