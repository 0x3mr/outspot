import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/navigation/app_routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_state_widgets.dart';
import '../../../core/widgets/app_tag_chip.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../models/spot_validation.dart';
import '../../../models/spot_vocabulary.dart';
import 'create_spot_review_screen.dart';

class CreateSpotDetailsScreen extends StatefulWidget {
  const CreateSpotDetailsScreen({super.key, this.pickImage});

  final Future<XFile?> Function(ImageSource source)? pickImage;

  @visibleForTesting
  static Future<XFile?> Function(ImageSource source)? debugPickImage;

  @override
  State<CreateSpotDetailsScreen> createState() =>
      _CreateSpotDetailsScreenState();
}

class _CreateSpotDetailsScreenState extends State<CreateSpotDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _placeNameController = TextEditingController();
  final _captionController = TextEditingController();
  final _selectedTags = <String>{};
  static const int _maxCaptionLength = SpotValidation.maxCaption;

  String? _selectedBudget;
  Uint8List? _selectedPhotoBytes;
  String? _selectedPhotoName;
  bool _isPickingPhoto = false;
  String? _feedback;

  static const int _maxPhotoBytes = 10 * 1024 * 1024;
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void dispose() {
    _placeNameController.dispose();
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    if (_isPickingPhoto) return;
    setState(() {
      _isPickingPhoto = true;
      _feedback = null;
    });
    try {
      final picker = widget.pickImage ?? CreateSpotDetailsScreen.debugPickImage;
      final XFile? picked = picker != null
          ? await picker(source)
          : await _imagePicker.pickImage(
              source: source,
              maxWidth: 1920,
              imageQuality: 85,
            );
      if (!mounted || picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        setState(() => _feedback = 'Selected photo is empty. Try another.');
        return;
      }
      if (bytes.length > _maxPhotoBytes) {
        setState(
          () => _feedback =
              'Photo is too large (max 10 MB). Choose a smaller image.',
        );
        return;
      }
      setState(() {
        _selectedPhotoBytes = bytes;
        _selectedPhotoName = picked.name;
        _feedback = null;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _feedback = 'Could not access photo. Check permissions.',
        );
      }
    } finally {
      if (mounted) setState(() => _isPickingPhoto = false);
    }
  }

  void _removePhoto() {
    setState(() {
      _selectedPhotoBytes = null;
      _selectedPhotoName = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final coordinates = ModalRoute.of(context)?.settings.arguments as LatLng?;
    final captionLength = _captionController.text.trim().runes.length;

    return Scaffold(
      appBar: AppBar(title: const Text('Add spot details')),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: AppSpacing.pageFor(MediaQuery.sizeOf(context).width),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.location_on,
                    size: 20,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      coordinates != null
                          ? 'Selected (${coordinates.latitude.toStringAsFixed(4)}°, ${coordinates.longitude.toStringAsFixed(4)}°)'
                          : 'Downtown Cairo',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Spot Photo',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              _buildPhotoSection(context),
              const SizedBox(height: AppSpacing.lg),
              AppTextField(
                label: 'Place name',
                hintText: 'e.g. Sunrise Cafe or Rooftop Viewpoint',
                controller: _placeNameController,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() {}),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Add a name for your spot'
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Caption',
                hintText: 'What should people know about this place?',
                controller: _captionController,
                maxLines: 4,
                onChanged: (_) => setState(() {}),
                validator: SpotValidation.caption,
              ),
              const SizedBox(height: AppSpacing.xs),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  '$captionLength / $_maxCaptionLength',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: captionLength > _maxCaptionLength
                        ? Theme.of(context).colorScheme.error
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Add tags', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final tag in SpotVocabulary.tags)
                    AppTagChip(
                      label: tag.label,
                      selected: _selectedTags.contains(tag.value),
                      onSelected: (selected) => setState(() {
                        if (selected) {
                          _selectedTags.add(tag.value);
                        } else {
                          _selectedTags.remove(tag.value);
                        }
                      }),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Budget', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final budget in SpotVocabulary.budgets)
                    ChoiceChip(
                      label: Text(budget.label),
                      selected: _selectedBudget == budget.value,
                      onSelected: (selected) {
                        if (selected) {
                          setState(() => _selectedBudget = budget.value);
                        }
                      },
                    ),
                  ChoiceChip(
                    label: const Text(SpotVocabulary.noBudgetLabel),
                    selected: _selectedBudget == null,
                    onSelected: (selected) {
                      if (selected) setState(() => _selectedBudget = null);
                    },
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              AppSubmitButton(
                label: 'Preview spot',
                enabled:
                    _captionController.text.trim().isNotEmpty &&
                    captionLength <= _maxCaptionLength,
                onPressed: _preview,
              ),
              if (_feedback != null) ...[
                const SizedBox(height: AppSpacing.sm),
                AppInlineValidationMessage(message: _feedback!),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _photoActions(List<Widget> actions) => LayoutBuilder(
    builder: (context, box) {
      if (box.maxWidth < 340 ||
          MediaQuery.textScalerOf(context).scale(14) > 17) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: actions,
        );
      }
      return Row(
        children: [
          Expanded(child: actions.first),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: actions.last),
        ],
      );
    },
  );

  Widget _buildPhotoSection(BuildContext context) {
    if (_selectedPhotoBytes != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 200,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(_selectedPhotoBytes!, fit: BoxFit.cover),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: IconButton.filledTonal(
                      tooltip: 'Remove photo',
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: _removePhoto,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          _photoActions([
            OutlinedButton.icon(
              onPressed: _isPickingPhoto
                  ? null
                  : () => _pickPhoto(ImageSource.camera),
              icon: const Icon(Icons.camera_alt_outlined, size: 18),
              label: const Text('Retake'),
            ),
            OutlinedButton.icon(
              onPressed: _isPickingPhoto
                  ? null
                  : () => _pickPhoto(ImageSource.gallery),
              icon: const Icon(Icons.photo_library_outlined, size: 18),
              label: const Text('Replace'),
            ),
          ]),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(
            Icons.add_photo_alternate_outlined,
            size: 40,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'No photo selected yet',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          Text(
            'Add a photo so others know what to expect',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _photoActions([
            OutlinedButton.icon(
              onPressed: _isPickingPhoto
                  ? null
                  : () => _pickPhoto(ImageSource.camera),
              icon: const Icon(Icons.camera_alt_outlined, size: 18),
              label: const Text('Take Photo'),
            ),
            OutlinedButton.icon(
              onPressed: _isPickingPhoto
                  ? null
                  : () => _pickPhoto(ImageSource.gallery),
              icon: const Icon(Icons.photo_library_outlined, size: 18),
              label: const Text('Choose from Gallery'),
            ),
          ]),
        ],
      ),
    );
  }

  void _preview() {
    if (!validateAndReveal(_formKey.currentState!)) return;
    if (_selectedPhotoBytes == null) {
      setState(() => _feedback = 'Please add a photo of your spot.');
      return;
    }

    final coordinates = ModalRoute.of(context)?.settings.arguments as LatLng?;

    Navigator.pushNamed(
      context,
      AppRoutes.createSpotReview,
      arguments: CreateSpotReviewArgs(
        placeName: _placeNameController.text.trim(),
        caption: _captionController.text.trim(),
        coordinates: coordinates,
        photoReference: _selectedPhotoName,
        photoBytes: _selectedPhotoBytes,
        photoFileName: _selectedPhotoName,
        tags: _selectedTags.toList(),
        budget: _selectedBudget,
      ),
    );
  }
}
