import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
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
import 'permission_settings.dart';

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
  bool _showSettings = false;
  final _photoKey = GlobalKey();

  void _photoError(String message, {bool settings = false}) {
    if (!mounted) return;
    setState(() {
      _feedback = message;
      _showSettings = settings;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final feedback = _photoKey.currentContext;
      if (feedback != null) Scrollable.ensureVisible(feedback, alignment: 0.5);
    });
  }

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
    FocusScope.of(context).unfocus();
    setState(() {
      _isPickingPhoto = true;
      _showSettings = false;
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
        _photoError('Selected photo is empty. Try another.');
        return;
      }
      if (bytes.length > _maxPhotoBytes) {
        _photoError('Photo is too large (max 10 MB). Choose a smaller image.');
        return;
      }
      setState(() {
        _selectedPhotoBytes = bytes;
        _selectedPhotoName = picked.name;
        _feedback = null;
      });
    } on PlatformException catch (error) {
      final denied = RegExp(
        'denied|restricted|permission',
        caseSensitive: false,
      ).hasMatch(error.code);
      final camera = source == ImageSource.camera;
      _photoError(
        denied
            ? camera
                  ? 'Camera access denied. Choose a gallery photo or allow access in Settings, then retry.'
                  : 'Photo access denied. Try the camera or allow access in Settings, then retry.'
            : camera
            ? 'Camera unavailable. Choose from Gallery or try again.'
            : 'Gallery unavailable. Try the camera or choose another photo.',
        settings: denied,
      );
    } catch (_) {
      _photoError(
        'Could not read the photo. Try another image or switch sources.',
      );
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
              Text(
                'Use the camera to take a spot photo or choose one from your gallery.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.xs),
              _buildPhotoSection(context),
              if (_isPickingPhoto)
                const LinearProgressIndicator(semanticsLabel: 'Opening photo'),
              if (_feedback != null) ...[
                const SizedBox(height: AppSpacing.sm),
                AppInlineValidationMessage(key: _photoKey, message: _feedback!),
                if (_showSettings)
                  TextButton(
                    onPressed: () => openPermissionSettings(context),
                    child: const Text('Open settings'),
                  ),
              ],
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
                    !_isPickingPhoto &&
                    _captionController.text.trim().isNotEmpty &&
                    captionLength <= _maxCaptionLength,
                onPressed: _preview,
              ),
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
    final photo = _selectedPhotoBytes;
    if (photo != null) {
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
                  Image.memory(
                    photo,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted && identical(photo, _selectedPhotoBytes)) {
                          _removePhoto();
                          _photoError(
                            'Could not display the photo. Choose another image.',
                          );
                        }
                      });
                      return const Center(
                        child: Icon(
                          Icons.broken_image_outlined,
                          semanticLabel: 'Photo unavailable',
                        ),
                      );
                    },
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: IconButton.filledTonal(
                      tooltip: 'Remove photo',
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: _isPickingPhoto ? null : _removePhoto,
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
    if (_isPickingPhoto) return;
    if (!validateAndReveal(_formKey.currentState!)) return;
    if (_selectedPhotoBytes == null) {
      _photoError('Please add a photo of your spot.');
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
