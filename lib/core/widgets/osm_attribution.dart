import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_theme.dart';

/// The licence credit OpenStreetMap requires. Keep it visible on every map:
/// never behind a toggle or under other controls.
class OsmAttribution extends StatelessWidget {
  const OsmAttribution({super.key});

  static final _copyright = Uri.https('www.openstreetmap.org', '/copyright');

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    child: Material(
      color: AppColors.surfaceWhite.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () async {
          try {
            await launchUrl(_copyright, mode: LaunchMode.externalApplication);
          } catch (_) {
            // No browser available; the credit itself is still on screen.
          }
        },
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Text(
            '© OpenStreetMap contributors',
            style: TextStyle(fontSize: 11, color: AppColors.midnightInk),
          ),
        ),
      ),
    ),
  );
}
