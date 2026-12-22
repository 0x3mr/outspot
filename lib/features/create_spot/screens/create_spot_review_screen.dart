import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../core/navigation/app_routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_state_widgets.dart';
import '../../../data/repositories/auth_error_messages.dart';
import '../../../data/repositories/auth_provider.dart';
import '../../../data/repositories/spot_provider.dart';
import '../../../data/repositories/spot_repository.dart';
import '../../../models/spot.dart';
import '../../../models/spot_validation.dart';
import '../../../models/spot_vocabulary.dart';

class CreateSpotReviewArgs {
  const CreateSpotReviewArgs({
    required this.placeName,
    required this.caption,
    this.coordinates,
    this.photoReference,
    this.photoBytes,
    this.photoFileName,
    this.tags = const [],
    this.budget,
  });

  /// Optional; may be empty.
  final String placeName;
  final String caption;
  final LatLng? coordinates;
  final String? photoReference;
  final Uint8List? photoBytes;
  final String? photoFileName;

  /// Stored [SpotVocabulary] tag values.
  final List<String> tags;

  /// Stored [SpotVocabulary] budget value, or null when not specified.
  final String? budget;
}

class CreateSpotReviewScreen extends StatefulWidget {
  const CreateSpotReviewScreen({super.key, required this.args});

  final CreateSpotReviewArgs args;

  @override
  State<CreateSpotReviewScreen> createState() => _CreateSpotReviewScreenState();
}

class _CreateSpotReviewScreenState extends State<CreateSpotReviewScreen> {
  bool _isPublishing = false;
  bool _uploading = false;
  late final _requestId = 'spot-${DateTime.now().microsecondsSinceEpoch}';
  String? _publishError;
  String? _pendingPhoto;

  CreateSpotReviewArgs get args => widget.args;

  String get _budgetText => args.budget == null
      ? SpotVocabulary.noBudgetLabel
      : SpotVocabulary.budgetLabel(args.budget!);

  Future<void> _publish() async {
    if (_isPublishing) return;

    final auth = context.read<AuthProvider>();
    if (!auth.canPerformProtectedActions) {
      Navigator.pushNamed(context, AppRoutes.signIn);
      return;
    }

    final validationError = _validateArgs();
    if (validationError != null) {
      setState(() => _publishError = validationError);
      return;
    }
    final author = auth.author;
    if (author == null) {
      setState(() => _publishError = AuthErrorMessages.missingProfile);
      return;
    }

    setState(() {
      _isPublishing = true;
      _uploading = args.photoBytes != null && _pendingPhoto == null;
      _publishError = null;
    });

    final repository = context.read<SpotRepository>();
    final spotProvider = context.read<SpotProvider>();
    String? uploadedPhotoUrl;

    try {
      if (args.photoBytes != null) {
        uploadedPhotoUrl =
            _pendingPhoto ??
            await repository.uploadSpotPhoto(
              bytes: args.photoBytes!,
              fileName: args.photoFileName ?? 'spot.jpg',
            );
      } else {
        uploadedPhotoUrl = args.photoReference;
      }

      if (mounted) setState(() => _uploading = false);
      final placeName = args.placeName.trim();
      final spot = Spot(
        id: _requestId,
        author: author,
        placeName: placeName.isEmpty ? null : placeName,
        caption: args.caption.trim(),
        latitude: args.coordinates!.latitude,
        longitude: args.coordinates!.longitude,
        photoReference: uploadedPhotoUrl,
        tags: args.tags,
        budgetLabel: args.budget,
        createdAt: DateTime.now().toUtc(),
      );

      await spotProvider.createSpot(spot);
      if (!mounted) return;
      setState(() => _isPublishing = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Spot published!'),
            duration: Duration(seconds: 2),
          ),
        );
      Navigator.popUntil(context, (route) => route.isFirst);
    } on PublishUnconfirmed {
      _pendingPhoto = uploadedPhotoUrl;
      if (!mounted) return;
      setState(() {
        _isPublishing = false;
        _publishError =
            'Could not confirm publication. Retry here to check without posting twice.';
      });
    } catch (_) {
      _pendingPhoto = null;
      if (uploadedPhotoUrl != null && args.photoBytes != null) {
        try {
          await repository.deleteSpotPhoto(uploadedPhotoUrl);
        } catch (_) {
          // Best-effort cleanup of orphaned storage object.
        }
      }
      if (!mounted) return;
      setState(() {
        _isPublishing = false;
        _publishError =
            'Could not publish your spot. Check your connection and try again.';
      });
    }
  }

  String? _validateArgs() {
    final error = SpotValidation.caption(args.caption);
    if (error != null) return error;
    if (!SpotValidation.validOptions(args.tags, args.budget)) {
      return 'Choose valid tags and a budget.';
    }
    if (!SpotValidation.validCoordinates(
      args.coordinates?.latitude,
      args.coordinates?.longitude,
    )) {
      return 'Select a location on the map before publishing.';
    }
    if (args.photoBytes == null &&
        (args.photoReference == null || args.photoReference!.trim().isEmpty)) {
      return 'Add a photo before publishing.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopScope(
      canPop: !_isPublishing,
      child: Scaffold(
        appBar: AppBar(title: const Text('Review your spot')),
        body: ListView(
          padding: AppSpacing.pageFor(MediaQuery.sizeOf(context).width),
          children: [
            Text(
              'Check your spot before publishing',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Make sure the details, tags, and budget are accurate.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              elevation: 0,
              color: theme.colorScheme.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        height: 180,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.secondaryContainer,
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (args.photoBytes != null)
                              Image.memory(args.photoBytes!, fit: BoxFit.cover)
                            else
                              Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.image,
                                    size: 48,
                                    color: theme.colorScheme.primary,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    args.photoReference ?? 'No photo attached',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            Positioned(
                              bottom: AppSpacing.sm,
                              left: AppSpacing.sm,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.payments_outlined,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      _budgetText,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (args.placeName.trim().isNotEmpty)
                      Text(
                        args.placeName,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    if (args.coordinates != null) ...[
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              '${args.coordinates!.latitude.toStringAsFixed(4)}°, ${args.coordinates!.longitude.toStringAsFixed(4)}°',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    Text(args.caption, style: theme.textTheme.bodyMedium),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Budget: $_budgetText',
                            style: TextStyle(
                              color: theme.colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (args.tags.isNotEmpty)
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final tag in args.tags)
                            Chip(
                              label: Text('#${SpotVocabulary.tagLabel(tag)}'),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                            ),
                        ],
                      )
                    else
                      Text(
                        'No tags added',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontStyle: FontStyle.italic,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_publishError != null) ...[
              const SizedBox(height: AppSpacing.md),
              AppInlineValidationMessage(message: _publishError!),
            ],
            const SizedBox(height: AppSpacing.xl),
            if (_isPublishing)
              Semantics(
                liveRegion: true,
                child: Text(
                  _uploading ? 'Uploading photo…' : 'Publishing spot…',
                  textAlign: TextAlign.center,
                ),
              ),
            AppSubmitButton(
              label: 'Publish spot',
              isSubmitting: _isPublishing,
              onPressed: _publish,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: 'Edit details',
              style: AppButtonStyle.secondary,
              icon: Icons.edit_outlined,
              onPressed: _isPublishing ? null : () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}
