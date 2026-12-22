import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

/// Opening settings does not imply a permission grant. The next explicit
/// location or picker action checks again, keeping the current draft intact.
Future<void> openPermissionSettings(
  BuildContext context, {
  bool locationServices = false,
}) async {
  bool opened;
  try {
    opened = await (locationServices
        ? Geolocator.openLocationSettings()
        : Geolocator.openAppSettings());
  } catch (_) {
    opened = false;
  }
  if (!opened && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          locationServices
              ? 'Open Settings and turn on Location, or move the pin manually.'
              : 'Open Settings, then Apps, Outspot and Permissions to change access.',
        ),
      ),
    );
  }
}
