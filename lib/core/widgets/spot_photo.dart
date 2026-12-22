import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import '../theme/app_theme.dart';

/// A spot's photo at a fixed [height], with a placeholder while it loads and
/// an illustration when there is no photo or it cannot be shown. The height
/// never changes, so slow or failed images do not move the list.
class SpotPhoto extends StatelessWidget {
  const SpotPhoto({super.key, required this.reference, required this.height});

  final String? reference;
  final double height;

  @override
  Widget build(BuildContext context) {
    final reference = this.reference;
    if (reference == null || reference.isEmpty) return _Fallback(height);
    if (!reference.startsWith('http')) {
      return Image.asset(
        reference,
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _Fallback(height),
      );
    }
    // Decode at content width instead of the full camera resolution. The feed
    // and the detail screen use the same width so they share one download.
    final width = math.min(
      MediaQuery.sizeOf(context).width,
      AppSpacing.maxContentWidth,
    );
    return Image.network(
      reference,
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
      cacheWidth: (width * MediaQuery.devicePixelRatioOf(context)).ceil(),
      frameBuilder: (_, child, frame, wasSynchronous) =>
          wasSynchronous || frame != null
          ? child
          : Container(
              height: height,
              color: AppColors.softLavender,
              alignment: Alignment.center,
              child: const Icon(
                Icons.image_outlined,
                semanticLabel: 'Loading photo',
                color: AppColors.electricPurple,
              ),
            ),
      errorBuilder: (_, _, _) => _Fallback(height),
    );
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback(this.height);

  final double height;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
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
          right: -15,
          bottom: -15,
          child: Icon(
            Icons.explore_rounded,
            size: 120,
            color: AppColors.electricPurple.withValues(alpha: 0.08),
          ),
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.85),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14A855F7),
                    blurRadius: 10,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                Icons.photo_camera_back_rounded,
                size: 24,
                color: AppColors.electricPurple,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Outspot place preview',
              style: TextStyle(
                color: AppColors.slateGray.withValues(alpha: 0.9),
                fontWeight: FontWeight.w600,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
