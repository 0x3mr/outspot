import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/app_loading_indicator.dart';
import '../../core/widgets/app_state_widgets.dart';
import '../../data/repositories/spot_provider.dart';
import '../../data/repositories/spot_repository.dart';
import '../../models/spot.dart';
import '../feed/widgets/spot_feed_list.dart';

/// One of the user's own lists of spots, such as Saved or Liked. Reloads when
/// [revision] changes, because the list can stay open while spots change
/// elsewhere.
class SpotCollectionList extends StatefulWidget {
  const SpotCollectionList({
    super.key,
    required this.name,
    required this.load,
    required this.revision,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.emptyIcon,
  });

  /// Lower case, as in "Your [name] spots could not be loaded."
  final String name;
  final Future<List<Spot>> Function(SpotRepository repository) load;
  final int Function(SpotProvider provider) revision;
  final String emptyTitle;
  final String emptyMessage;
  final IconData emptyIcon;

  @override
  State<SpotCollectionList> createState() => _SpotCollectionListState();
}

class _SpotCollectionListState extends State<SpotCollectionList> {
  late Future<List<Spot>> _spots;
  int? _revision;

  @override
  void initState() {
    super.initState();
    _spots = _load();
  }

  Future<List<Spot>> _load() => widget.load(context.read<SpotRepository>());

  Future<void> _reload() async {
    final spots = _load();
    setState(() {
      _spots = spots;
    });
    try {
      await spots;
    } catch (_) {
      // FutureBuilder displays the failure. RefreshIndicator needs completion.
    }
  }

  @override
  Widget build(BuildContext context) {
    final revision = context.select<SpotProvider?, int?>(
      (provider) => provider == null ? null : widget.revision(provider),
    );
    if (_revision != revision) {
      final isFirstBuild = _revision == null;
      _revision = revision;
      if (!isFirstBuild) _spots = _load();
    }
    return FutureBuilder<List<Spot>>(future: _spots, builder: _buildState);
  }

  Widget _buildState(BuildContext context, AsyncSnapshot<List<Spot>> snapshot) {
    if (snapshot.connectionState != ConnectionState.done) {
      return AppLoadingIndicator(label: 'Loading ${widget.name} spots');
    }
    if (snapshot.hasError) {
      return AppErrorState(
        message: 'Your ${widget.name} spots could not be loaded.',
        onRetry: _reload,
      );
    }
    final spots = snapshot.data ?? const <Spot>[];
    if (spots.isEmpty) {
      return RefreshIndicator(
        onRefresh: _reload,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: AppEmptyState(
                title: widget.emptyTitle,
                message: widget.emptyMessage,
                icon: widget.emptyIcon,
              ),
            ),
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _reload,
      child: SpotFeedList(spots: spots),
    );
  }
}
