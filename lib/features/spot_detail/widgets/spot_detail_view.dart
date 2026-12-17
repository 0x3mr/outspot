import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/navigation/app_routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_state_widgets.dart';
import '../../../core/widgets/app_tag_chip.dart';
import '../../../data/fixtures/sample_data.dart';
import '../../../data/repositories/auth_error_messages.dart';
import '../../../data/repositories/auth_provider.dart';
import '../../../data/repositories/spot_provider.dart';
import '../../../data/repositories/spot_repository.dart';
import '../../../models/comment.dart';
import '../../../models/profile.dart';
import '../../../models/spot.dart';
import '../../../models/spot_validation.dart';
import '../../../models/spot_vocabulary.dart';

class SpotDetailView extends StatefulWidget {
  const SpotDetailView({super.key, required this.spot});

  final Spot spot;

  @override
  State<SpotDetailView> createState() => _SpotDetailViewState();
}

class _SpotDetailViewState extends State<SpotDetailView> {
  final TextEditingController _commentController = TextEditingController();

  late Spot _spot = widget.spot;
  List<Comment> _comments = const [];
  bool _isLoadingComments = false;
  String? _commentsError;
  bool _isLiked = false;
  bool _isSaved = false;
  bool _isTogglingLike = false;
  bool _isTogglingSave = false;
  bool _isSubmittingComment = false;
  Comment? _pendingComment;
  final _deletingComments = <String>{};
  bool _isMutatingSpot = false;

  SpotRepository? get _repository => _maybeRead<SpotRepository>(context);
  SpotProvider? get _spotProvider => _maybeRead<SpotProvider>(context);
  AuthProvider? get _authProvider => _maybeWatch<AuthProvider>(context);

  @override
  void initState() {
    super.initState();
    final repo = _maybeRead<SpotRepository>(context);
    if (repo == null) {
      _comments = sampleComments
          .where((c) => c.spotId == widget.spot.id)
          .toList(growable: false);
    } else {
      _isLoadingComments = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadDetailState();
      });
    }
  }

  @override
  void didUpdateWidget(covariant SpotDetailView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.spot.id != oldWidget.spot.id) {
      _pendingComment = null;
      _spot = widget.spot;
      if (_repository == null) {
        _comments = sampleComments
            .where((c) => c.spotId == widget.spot.id)
            .toList(growable: false);
      } else {
        _loadDetailState();
      }
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _loadDetailState() async {
    final repo = _repository;
    if (repo == null) return;
    setState(() {
      _isLoadingComments = true;
      _commentsError = null;
    });
    try {
      final results = await Future.wait([
        repo.listComments(_spot.id),
        repo.isSpotLiked(_spot.id),
        repo.isSpotSaved(_spot.id),
        repo.getSpot(_spot.id),
      ]);
      if (!mounted) return;
      setState(() {
        _comments = results[0] as List<Comment>;
        _isLiked = results[1] as bool;
        _isSaved = results[2] as bool;
        final latestSpot = results[3] as Spot?;
        if (latestSpot != null) {
          _spot = latestSpot;
        }
        _isLoadingComments = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _commentsError = 'Could not load comments. Please try again.';
        _isLoadingComments = false;
      });
    }
  }

  bool _requireSignedIn() {
    final auth = _maybeRead<AuthProvider>(context);
    if (auth != null && !auth.canPerformProtectedActions) {
      Navigator.pushNamed(context, AppRoutes.signIn);
      return false;
    }
    return true;
  }

  Future<void> _toggleLike() async {
    if (_isTogglingLike) return;
    final repo = _repository;
    if (repo == null) {
      _showNotice('Likes require a repository connection.');
      return;
    }
    if (!_requireSignedIn()) return;

    setState(() => _isTogglingLike = true);
    try {
      final provider = _spotProvider;
      Spot? refreshed;
      if (_isLiked) {
        if (provider != null) {
          refreshed = await provider.unlikeSpot(_spot.id);
        } else {
          await repo.unlikeSpot(_spot.id);
          refreshed = await repo.getSpot(_spot.id);
        }
      } else {
        if (provider != null) {
          refreshed = await provider.likeSpot(_spot.id);
        } else {
          await repo.likeSpot(_spot.id);
          refreshed = await repo.getSpot(_spot.id);
        }
      }
      if (!mounted) return;
      setState(() {
        _isLiked = !_isLiked;
        if (refreshed != null) _spot = refreshed;
      });
    } catch (_) {
      if (mounted) _showNotice('Could not update like. Try again.');
    } finally {
      if (mounted) setState(() => _isTogglingLike = false);
    }
  }

  Future<void> _toggleSave() async {
    if (_isTogglingSave) return;
    final repo = _repository;
    if (repo == null) {
      _showNotice('Saving requires a repository connection.');
      return;
    }
    if (!_requireSignedIn()) return;

    setState(() => _isTogglingSave = true);
    try {
      final provider = _spotProvider;
      if (_isSaved) {
        if (provider != null) {
          await provider.unsaveSpot(_spot.id);
        } else {
          await repo.unsaveSpot(_spot.id);
        }
      } else {
        if (provider != null) {
          await provider.saveSpot(_spot.id);
        } else {
          await repo.saveSpot(_spot.id);
        }
      }
      if (!mounted) return;
      setState(() => _isSaved = !_isSaved);
    } catch (_) {
      if (mounted) _showNotice('Could not update saved places. Try again.');
    } finally {
      if (mounted) setState(() => _isTogglingSave = false);
    }
  }

  Future<void> _submitComment() async {
    if (_isSubmittingComment) return;
    final repo = _repository;
    if (repo == null) return;
    if (!_requireSignedIn()) return;

    final trimmed = _commentController.text.trim();
    final error = SpotValidation.comment(trimmed);
    if (error != null) {
      _showNotice(error);
      return;
    }

    final auth = _maybeRead<AuthProvider>(context);
    final author = auth == null ? sampleProfile : auth.author;
    if (author == null) {
      _showNotice(AuthErrorMessages.missingProfile);
      return;
    }

    setState(() => _isSubmittingComment = true);
    try {
      if (_pendingComment?.text != trimmed ||
          _pendingComment?.author.id != author.id) {
        _pendingComment = Comment(
          id: 'comment-${DateTime.now().microsecondsSinceEpoch}',
          spotId: _spot.id,
          author: author,
          text: trimmed,
          createdAt: DateTime.now().toUtc(),
        );
      }
      final created = await repo.addComment(_pendingComment!);
      _pendingComment = null;
      if (!mounted) return;
      _commentController.clear();
      setState(() {
        if (!_comments.any((c) => c.id == created.id)) {
          _comments = [..._comments, created];
        }
        _commentsError = null;
      });
    } catch (_) {
      if (mounted) _showNotice('Could not post comment. Try again.');
    } finally {
      if (mounted) setState(() => _isSubmittingComment = false);
    }
  }

  Future<void> _deleteComment(Comment comment) async {
    final repo = _repository;
    if (repo == null || _deletingComments.contains(comment.id)) return;
    setState(() => _deletingComments.add(comment.id));
    try {
      await repo.deleteComment(comment.id);
      if (!mounted) return;
      setState(() {
        _comments = _comments
            .where((item) => item.id != comment.id)
            .toList(growable: false);
      });
    } catch (_) {
      if (mounted) _showNotice('Could not delete comment. Try again.');
    } finally {
      if (mounted) setState(() => _deletingComments.remove(comment.id));
    }
  }

  Future<void> _editSpot() async {
    if (_isMutatingSpot) return;
    final repo = _repository;
    if (repo == null || !_requireSignedIn()) return;

    final updated = await showDialog<Spot>(
      context: context,
      builder: (_) => _EditSpotDialog(spot: _spot),
    );

    if (updated == null || !mounted) return;
    setState(() => _isMutatingSpot = true);
    try {
      final provider = _spotProvider;
      final savedSpot = provider != null
          ? await provider.editSpot(updated)
          : await repo.editSpot(updated);
      if (!mounted) return;
      setState(() => _spot = savedSpot);
      _showNotice('Spot updated');
    } catch (_) {
      if (mounted) _showNotice('Could not update spot. Try again.');
    } finally {
      if (mounted) setState(() => _isMutatingSpot = false);
    }
  }

  Future<void> _deleteSpot() async {
    if (_isMutatingSpot) return;
    final repo = _repository;
    if (repo == null || !_requireSignedIn()) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete spot?'),
        content: const Text(
          'This removes the spot and its comments permanently.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _isMutatingSpot = true);
    try {
      final provider = _spotProvider;
      if (provider != null) {
        await provider.deleteSpot(_spot.id);
      } else {
        await repo.deleteSpot(_spot.id);
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() => _isMutatingSpot = false);
        _showNotice('Could not delete spot. Try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = _authProvider;
    final currentUserId = auth?.profile?.id;
    final isOwner =
        auth != null &&
        auth.canPerformProtectedActions &&
        currentUserId != null &&
        currentUserId == _spot.author.id;

    return ListView(
      padding: AppSpacing.pageFor(MediaQuery.sizeOf(context).width),
      children: [
        _buildPhotoHeader(context),
        const SizedBox(height: AppSpacing.md),
        _buildSpotInfoCard(context, isOwner: isOwner),
        const SizedBox(height: AppSpacing.md),
        _buildSocialActionBar(context),
        const SizedBox(height: AppSpacing.lg),
        _buildCommentsSection(context, currentUserId: currentUserId),
      ],
    );
  }

  Widget _buildPhotoHeader(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        children: [
          _buildPhoto(context),
          if (_spot.budgetLabel != null)
            Positioned(
              bottom: AppSpacing.sm,
              left: AppSpacing.sm,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: AppColors.midnightInk.withValues(alpha: 0.75),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      SpotVocabulary.budgetLabel(_spot.budgetLabel!),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPhoto(BuildContext context) {
    final photoRef = _spot.photoReference;
    if (photoRef != null && photoRef.isNotEmpty) {
      if (photoRef.startsWith('http')) {
        return Image.network(
          photoRef,
          height: 240,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _buildFallback(context),
        );
      }
      return Image.asset(
        photoRef,
        height: 240,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildFallback(context),
      );
    }
    return _buildFallback(context);
  }

  Widget _buildFallback(BuildContext context) {
    return Container(
      height: 220,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.softLavender,
            AppColors.paleCyan.withValues(alpha: 0.8),
          ],
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            right: -20,
            bottom: -20,
            child: Icon(
              Icons.explore_rounded,
              size: 160,
              color: AppColors.electricPurple.withValues(alpha: 0.08),
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.85),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x14A855F7),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.photo_camera_back_rounded,
                  size: 28,
                  color: AppColors.electricPurple,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Outspot place preview',
                style: TextStyle(
                  color: AppColors.slateGray.withValues(alpha: 0.9),
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSpotInfoCard(BuildContext context, {required bool isOwner}) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.softBorder),
        boxShadow: const [AppColors.subtleCardShadow],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_spot.placeName != null || isOwner) ...[
            Row(
              children: [
                if (_spot.placeName != null) ...[
                  const Icon(
                    Icons.location_on_rounded,
                    size: 22,
                    color: AppColors.electricPurple,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      _spot.placeName!,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.midnightInk,
                      ),
                    ),
                  ),
                ] else
                  const Spacer(),
                if (isOwner) ...[
                  IconButton(
                    tooltip: 'Edit spot',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: _isMutatingSpot ? null : _editSpot,
                  ),
                  IconButton(
                    tooltip: 'Delete spot',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: _isMutatingSpot ? null : _deleteSpot,
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: AppColors.softLavender,
                child: Text(
                  _spot.author.username.characters.first.toUpperCase(),
                  style: const TextStyle(
                    color: AppColors.deepViolet,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _spot.author.displayName ?? 'Unknown',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.midnightInk,
                      ),
                    ),
                    Text(
                      '@${_spot.author.username}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.slateGray,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            _spot.caption,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: AppColors.midnightInk.withValues(alpha: 0.9),
              height: 1.5,
            ),
          ),
          if (_spot.tags.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final tag in _spot.tags)
                  AppTagChip(label: SpotVocabulary.tagLabel(tag)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSocialActionBar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.softBorder),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceAround,
        children: [
          _SocialActionButton(
            busy: _isTogglingLike,
            icon: _isLiked
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            semanticLabel: _isLiked ? 'Unlike spot' : 'Like spot',
            label: '${_spot.likeCount ?? 0}',
            color: _isLiked ? AppColors.deepViolet : AppColors.midnightInk,
            onTap: _isTogglingLike ? null : _toggleLike,
          ),
          _SocialActionButton(
            busy: _isTogglingSave,
            icon: _isSaved
                ? Icons.bookmark_rounded
                : Icons.bookmark_border_rounded,
            label: _isSaved ? 'Saved' : 'Save',
            color: _isSaved ? AppColors.deepViolet : AppColors.midnightInk,
            onTap: _isTogglingSave ? null : _toggleSave,
          ),
          _SocialActionButton(
            icon: Icons.chat_bubble_outline_rounded,
            semanticLabel: 'Comments',
            label: '${_comments.length}',
            onTap: null,
          ),
          _SocialActionButton(
            icon: Icons.share_outlined,
            label: 'Share',
            onTap: () => _showNotice('Sharing available soon'),
          ),
        ],
      ),
    );
  }

  void _showNotice(String message) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _buildCommentsSection(
    BuildContext context, {
    required String? currentUserId,
  }) {
    final hasRepo = _repository != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Comments',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: AppColors.midnightInk,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.softLavender,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${_comments.length}',
                style: const TextStyle(
                  color: AppColors.deepViolet,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (_isLoadingComments)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_commentsError != null)
          AppErrorState(message: _commentsError!, onRetry: _loadDetailState)
        else if (_comments.isEmpty)
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.softBorder),
            ),
            child: const Text(
              'No comments yet. Be the first to start the conversation!',
              style: TextStyle(color: AppColors.slateGray, fontSize: 13),
            ),
          )
        else
          Column(
            children: [
              for (final comment in _comments)
                Container(
                  margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.softBorder),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: AppColors.softLavender,
                        child: Text(
                          comment.author.username.characters.first
                              .toUpperCase(),
                          style: const TextStyle(
                            color: AppColors.deepViolet,
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: AppSpacing.xs,
                              children: [
                                Text(
                                  _commentAuthorName(comment.author),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    color: AppColors.midnightInk,
                                  ),
                                ),
                                Text(
                                  _formatCommentTime(comment.createdAt),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.slateGray,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              comment.text,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.midnightInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (hasRepo &&
                          currentUserId != null &&
                          currentUserId == comment.author.id)
                        IconButton(
                          tooltip: 'Delete comment',
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: _deletingComments.contains(comment.id)
                              ? null
                              : () => _deleteComment(comment),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _commentController,
                enabled: hasRepo && !_isSubmittingComment,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _submitComment(),
                decoration: InputDecoration(
                  hintText: hasRepo
                      ? 'Add a comment...'
                      : 'Comments unavailable in static preview',
                  filled: true,
                  fillColor: AppColors.surfaceWhite,
                  prefixIcon: const Icon(Icons.mode_comment_outlined, size: 20),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: AppColors.softBorder),
                  ),
                  disabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: AppColors.softBorder),
                  ),
                ),
              ),
            ),
            if (hasRepo) ...[
              const SizedBox(width: AppSpacing.xs),
              IconButton.filled(
                tooltip: 'Post comment',
                onPressed: _isSubmittingComment ? null : _submitComment,
                icon: _isSubmittingComment
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          semanticsLabel: 'Posting comment',
                        ),
                      )
                    : const Icon(Icons.send_rounded),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _SocialActionButton extends StatelessWidget {
  const _SocialActionButton({
    required this.icon,
    required this.label,
    this.semanticLabel,
    this.busy = false,
    required this.onTap,
    this.color = AppColors.midnightInk,
  });

  final IconData icon;
  final String label;
  final String? semanticLabel;
  final bool busy;
  final VoidCallback? onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (busy)
                const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: 'Saving',
                  ),
                )
              else
                Icon(
                  icon,
                  semanticLabel: semanticLabel,
                  size: 18,
                  color: color,
                ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

T? _maybeRead<T>(BuildContext context) {
  try {
    return context.read<T>();
  } on ProviderNotFoundException {
    return null;
  }
}

T? _maybeWatch<T>(BuildContext context) {
  try {
    return context.watch<T>();
  } on ProviderNotFoundException {
    return null;
  }
}

String _formatCommentTime(DateTime createdAt) {
  final local = createdAt.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.year}-$month-$day $hour:$minute';
}

/// The commenter's display name, so profile edits show on their comments;
/// falls back to the username when no display name is set.
String _commentAuthorName(Profile author) {
  final name = author.displayName?.trim();
  return name == null || name.isEmpty ? '@${author.username}' : name;
}

/// Edits a spot's place, caption, tags, and budget. Owns its text
/// controllers so they stay alive until the dialog has fully closed.
class _EditSpotDialog extends StatefulWidget {
  const _EditSpotDialog({required this.spot});

  final Spot spot;

  @override
  State<_EditSpotDialog> createState() => _EditSpotDialogState();
}

class _EditSpotDialogState extends State<_EditSpotDialog> {
  String? _captionError;
  late final TextEditingController _placeController = TextEditingController(
    text: widget.spot.placeName ?? '',
  );
  late final TextEditingController _captionController = TextEditingController(
    text: widget.spot.caption,
  );
  // Known tags/budgets (including rows saved with labels) are normalized to
  // vocabulary values; anything else is kept unchanged.
  late final Set<String> _selectedTags = {
    for (final tag in widget.spot.tags) SpotVocabulary.tagValue(tag) ?? tag,
  };
  late String? _selectedBudget = widget.spot.budgetLabel == null
      ? null
      : SpotVocabulary.budgetValue(widget.spot.budgetLabel!) ??
            widget.spot.budgetLabel;

  @override
  void dispose() {
    _placeController.dispose();
    _captionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit spot'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _placeController,
              decoration: const InputDecoration(labelText: 'Place name'),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _captionController,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'Caption',
                errorText: _captionError,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            StatefulBuilder(
              builder: (context, setDialogState) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tags', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final tag in SpotVocabulary.tags)
                        AppTagChip(
                          label: tag.label,
                          selected: _selectedTags.contains(tag.value),
                          onSelected: (selected) => setDialogState(() {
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
                  Text('Budget', style: Theme.of(context).textTheme.titleSmall),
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
                              setDialogState(
                                () => _selectedBudget = budget.value,
                              );
                            }
                          },
                        ),
                      ChoiceChip(
                        label: const Text(SpotVocabulary.noBudgetLabel),
                        selected: _selectedBudget == null,
                        onSelected: (selected) {
                          if (selected) {
                            setDialogState(() => _selectedBudget = null);
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final caption = _captionController.text.trim();
            final error = SpotValidation.caption(caption);
            if (error != null) {
              setState(() => _captionError = error);
              return;
            }
            final place = _placeController.text.trim();
            Navigator.pop(
              context,
              Spot(
                id: widget.spot.id,
                author: widget.spot.author,
                caption: caption,
                createdAt: widget.spot.createdAt,
                placeName: place.isEmpty ? null : place,
                latitude: widget.spot.latitude,
                longitude: widget.spot.longitude,
                photoReference: widget.spot.photoReference,
                tags: _selectedTags.toList(growable: false),
                budgetLabel: _selectedBudget,
                likeCount: widget.spot.likeCount,
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
