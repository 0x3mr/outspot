import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:provider/provider.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/osm_attribution.dart';
import '../../../core/widgets/recoverable_tiles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/fixtures/sample_data.dart';
import '../../../data/repositories/spot_provider.dart';
import '../../../models/spot.dart';
import '../../search/widgets/spot_filter_bar.dart';
import '../widgets/spot_marker_preview.dart';

/// Explore screen that renders an interactive OpenStreetMap via flutter_map.
///
/// Sample spot coordinates are plotted as tappable markers. Tapping a marker
/// shows a preview card at the bottom. The map does **not** request device
/// location automatically.
class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final MapController _mapController = MapController();

  /// The currently selected spot (shown in the bottom preview card).
  Spot? _selectedSpot;

  /// Centre the map on Cairo, Egypt where the sample data lives.
  static final _defaultCenter = LatLng(30.0370, 31.2270);
  static const _defaultZoom = 12.5;

  /// Enough for this release, and still one light request.
  static const _maxMarkers = 500;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = _maybeReadProvider(context);
      if (provider != null &&
          provider.spots.isEmpty &&
          !provider.isLoading &&
          provider.error == null) {
        provider.loadSpots();
      }
    });
  }

  SpotProvider? _maybeReadProvider(BuildContext context) {
    try {
      return context.read<SpotProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  SpotProvider? _maybeWatchProvider(BuildContext context) {
    try {
      return context.watch<SpotProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  bool _hasValidCoordinates(Spot spot) {
    final lat = spot.latitude;
    final lng = spot.longitude;
    if (lat == null || lng == null) return false;
    return lat.isFinite &&
        lng.isFinite &&
        lat >= -90 &&
        lat <= 90 &&
        lng >= -180 &&
        lng <= 180;
  }

  Spot? _reconcileSelectedSpot(List<Spot> spots) {
    final selected = _selectedSpot;
    if (selected == null) return null;
    for (final spot in spots) {
      if (spot.id == selected.id && _hasValidCoordinates(spot)) {
        return spot;
      }
    }
    return null;
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Widget _buildStatusChip(
    SpotProvider? provider,
    List<Spot> mappableSpots,
    bool isLoading,
    String? error,
  ) {
    return error != null
        ? _MapStatusChip(
            icon: Icons.error_outline_rounded,
            label: mappableSpots.isEmpty
                ? 'Could not load map spots'
                : 'Could not refresh map spots',
            actionLabel: 'Retry',
            onAction: provider?.refresh,
          )
        : isLoading && mappableSpots.isEmpty
        ? const _MapStatusChip(
            icon: Icons.hourglass_top_rounded,
            label: 'Loading spots...',
          )
        : mappableSpots.isEmpty && !(provider?.filter.isEmpty ?? true)
        ? _MapStatusChip(
            icon: Icons.search_off_rounded,
            label: 'No spots match',
            actionLabel: 'Clear filters',
            onAction: provider!.clearFilter,
          )
        : mappableSpots.isEmpty
        ? const _MapStatusChip(
            icon: Icons.place_outlined,
            label: 'No mapped spots yet',
          )
        : _MapStatusChip(
            icon: Icons.explore_rounded,
            label:
                (provider?.hasMore ?? false) &&
                    provider!.spots.length >= _maxMarkers
                ? 'Showing the newest $_maxMarkers spots'
                : 'Find a spot nearby',
          );
  }

  // ───────────────────────── build ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = _maybeWatchProvider(context);
    final allSpots = provider?.spots ?? sampleSpots;
    final mappableSpots = allSpots
        .where(_hasValidCoordinates)
        .toList(growable: false);
    final selectedSpot = _reconcileSelectedSpot(mappableSpots);
    final isLoading = provider?.isLoading ?? false;
    final error = provider?.error;

    // The feed pages, but the map should show every matching place. A hidden
    // tab waits until it is opened.
    if (provider != null &&
        Visibility.of(context) &&
        provider.hasMore &&
        !isLoading &&
        !provider.isLoadingMore &&
        error == null &&
        provider.spots.isNotEmpty &&
        provider.spots.length < _maxMarkers) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) provider.loadUpTo(_maxMarkers);
      });
    }

    return Stack(
      children: [
        // ── Map ──
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _defaultCenter,
            initialZoom: _defaultZoom,
            minZoom: 3,
            maxZoom: 18,
            // Deselect marker when tapping empty map area.
            onTap: (tapPosition, point) => _clearSelection(),
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all,
            ),
          ),
          children: [
            // ── Tile layer (OpenStreetMap) ──
            RecoverableTiles(refresh: provider?.successfulLoads ?? 0),

            // ── Markers ──
            MarkerLayer(markers: _buildMarkers(mappableSpots, selectedSpot)),
          ],
        ),

        // ── Search/filter bar and status banner ──
        Positioned(
          top: AppSpacing.md,
          left: AppSpacing.md,
          right: AppSpacing.md,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.maxContentWidth,
              ),
              child: Column(
                children: [
                  if (provider != null) ...[
                    const SpotFilterBar(),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                  _buildStatusChip(provider, mappableSpots, isLoading, error),
                ],
              ),
            ),
          ),
        ),

        // ── Attribution, re-centre button and preview card ──
        // Stacked in one column so the card pushes the attribution up instead
        // of covering it, whatever its height.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.sm,
                  0,
                  AppSpacing.md,
                  selectedSpot != null ? AppSpacing.sm : AppSpacing.xl,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Flexible(child: OsmAttribution()),
                    const Spacer(),
                    _MapActionButton(
                      icon: Icons.my_location_rounded,
                      tooltip: 'Re-centre map',
                      onPressed: _recentre,
                    ),
                  ],
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: selectedSpot != null
                    ? _BottomPreviewCard(
                        spot: selectedSpot,
                        onClose: _clearSelection,
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ───────────────────────── markers ─────────────────────────

  List<Marker> _buildMarkers(List<Spot> mappableSpots, Spot? selectedSpot) {
    return mappableSpots.map((spot) {
      final isSelected = selectedSpot?.id == spot.id;

      return Marker(
        width: 48,
        height: 48,
        point: LatLng(spot.latitude!, spot.longitude!),
        child: Semantics(
          button: true,
          label: spot.placeName ?? spot.caption,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _selectSpot(spot),
            child: AnimatedScale(
              scale: isSelected ? 1.25 : 1.0,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutBack,
              child: _SpotPin(isSelected: isSelected),
            ),
          ),
        ),
      );
    }).toList();
  }

  // ───────────────────────── actions ─────────────────────────

  void _selectSpot(Spot spot) {
    setState(() => _selectedSpot = spot);

    // Smoothly animate the map to the selected marker.
    _mapController.move(
      LatLng(spot.latitude!, spot.longitude!),
      _mapController.camera.zoom.clamp(13.0, 18.0),
    );
  }

  void _clearSelection() {
    if (_selectedSpot != null) {
      setState(() => _selectedSpot = null);
    }
  }

  void _recentre() {
    _mapController.move(_defaultCenter, _defaultZoom);
    _clearSelection();
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Private helper widgets
// ─────────────────────────────────────────────────────────────────────────────

/// Gradient pin icon used for each map marker.
class _SpotPin extends StatelessWidget {
  const _SpotPin({required this.isSelected});

  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: isSelected ? 36 : 30,
          height: isSelected ? 36 : 30,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppColors.primaryGradient,
            border: Border.all(color: Colors.white, width: isSelected ? 3 : 2),
            boxShadow: [
              if (isSelected) AppColors.glowShadow,
              const BoxShadow(
                color: Color(0x33000000),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: const Icon(Icons.place_rounded, color: Colors.white, size: 16),
        ),
        // Small triangle pointer beneath the circle.
        CustomPaint(
          size: const Size(10, 6),
          painter: _PinPointerPainter(
            color: isSelected ? AppColors.deepViolet : AppColors.electricPurple,
          ),
        ),
      ],
    );
  }
}

/// Paints a tiny downward-pointing triangle below the marker circle.
class _PinPointerPainter extends CustomPainter {
  _PinPointerPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = ui.Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _PinPointerPainter old) => old.color != color;
}

/// Small circular action button overlaid on the map.
class _MapActionButton extends StatelessWidget {
  const _MapActionButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.surfaceWhite.withValues(alpha: 0.94),
        border: Border.all(color: AppColors.softBorder),
        boxShadow: const [AppColors.subtleCardShadow],
      ),
      child: IconButton(
        icon: Icon(icon, color: AppColors.electricPurple, size: 22),
        tooltip: tooltip,
        onPressed: onPressed,
      ),
    );
  }
}

/// Preview card that slides up from the bottom when a marker is tapped.
class _MapStatusChip extends StatelessWidget {
  const _MapStatusChip({
    required this.icon,
    required this.label,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String label;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.softBorder),
        boxShadow: const [AppColors.subtleCardShadow],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: AppColors.electricPurple),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.midnightInk,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(width: AppSpacing.xs),
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(48, 48),
              ),
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

class _BottomPreviewCard extends StatelessWidget {
  const _BottomPreviewCard({required this.spot, required this.onClose});

  final Spot spot;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: const Border(top: BorderSide(color: AppColors.softBorder)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 20,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── Drag handle ──
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.softBorder,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              // ── Close button row ──
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: 'Close spot preview',
                    onPressed: onClose,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              // ── Spot preview card (reuses existing widget) ──
              SpotMarkerPreview(spot: spot, isSelected: true),
            ],
          ),
        ),
      ),
    );
  }
}
