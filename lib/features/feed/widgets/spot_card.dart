import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_tag_chip.dart';
import '../../../core/widgets/spot_card_shell.dart';
import '../../../core/widgets/spot_photo.dart';
import '../../../models/spot.dart';
import '../../../models/spot_vocabulary.dart';
import '../../profile/widgets/profile_avatar.dart';

class SpotCard extends StatelessWidget {
  const SpotCard({super.key, required this.spot, this.onTap});

  final Spot spot;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SpotCardShell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              children: [
                SpotPhoto(reference: spot.photoReference, height: 175),
                Positioned(
                  top: AppSpacing.sm,
                  right: AppSpacing.sm,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.8),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.6),
                          ),
                        ),
                        child: Icon(
                          spot.isSaved
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          semanticLabel: spot.isSaved ? 'Saved' : 'Not saved',
                          size: 19,
                          color: AppColors.midnightInk,
                        ),
                      ),
                    ),
                  ),
                ),
                if (spot.budgetLabel != null)
                  Positioned(
                    bottom: AppSpacing.sm,
                    left: AppSpacing.sm,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            color: AppColors.midnightInk.withValues(
                              alpha: 0.75,
                            ),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            SpotVocabulary.budgetLabel(spot.budgetLabel!),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (spot.placeName != null) ...[
            Row(
              children: [
                const Icon(
                  Icons.location_on_rounded,
                  size: 18,
                  color: AppColors.electricPurple,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    spot.placeName!,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.midnightInk,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          Text(
            spot.caption,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppColors.midnightInk.withValues(alpha: 0.88),
              height: 1.4,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              AuthorAvatar(author: spot.author, radius: 13),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  '@${spot.author.username}',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.slateGray,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.favorite_rounded,
                    size: 16,
                    color: AppColors.electricPurple,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${spot.likeCount ?? 0}',
                    style: const TextStyle(
                      color: AppColors.midnightInk,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (spot.tags.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final tag in spot.tags.take(3))
                  AppTagChip(label: SpotVocabulary.tagLabel(tag)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
