import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

/// Keep the camera and markers intact. Only retry failed tiles still in use.
class RecoverableTiles extends StatefulWidget {
  const RecoverableTiles({super.key, this.refresh = 0, this.tileProvider});

  final int refresh;
  final TileProvider? tileProvider;

  @override
  State<RecoverableTiles> createState() => _RecoverableTilesState();
}

class _RecoverableTilesState extends State<RecoverableTiles> {
  final _failed = <TileImage>{};
  late final AppLifecycleListener _lifecycle;
  late final _tiles = TileLayer(
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    userAgentPackageName: 'com.outspot.app',
    maxZoom: 19,
    // Viewed tiles are cached on disk as the tile usage policy requires.
    // No area is downloaded in advance or kept for offline use.
    tileProvider:
        widget.tileProvider ??
        NetworkTileProvider(
          cachingProvider: BuiltInMapCachingProvider.getOrCreateInstance(
            maxCacheSize: 100 * 1000 * 1000,
          ),
        ),
    errorTileCallback: (tile, error, stack) {
      if (!mounted) return;
      _failed.removeWhere((t) => t.cancelLoading.isCompleted);
      if (_failed.add(tile) && _failed.length == 1) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() {});
        });
        WidgetsBinding.instance.ensureVisualUpdate();
      }
    },
  );

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _retry);
  }

  @override
  void didUpdateWidget(RecoverableTiles oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refresh != oldWidget.refresh && _failed.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _retry());
    }
  }

  void _retry() {
    if (!mounted || _failed.isEmpty) return;
    final failed = _failed.toList();
    setState(_failed.clear);
    for (final tile in failed) {
      if (tile.loadError && !tile.cancelLoading.isCompleted) tile.load();
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      _tiles,
      if (_failed.isNotEmpty)
        Positioned(
          right: 12,
          bottom: 76,
          child: IconButton.filledTonal(
            style: IconButton.styleFrom(minimumSize: const Size.square(48)),
            tooltip: 'Retry map tiles',
            onPressed: _retry,
            icon: const Icon(Icons.refresh),
          ),
        ),
    ],
  );
}
