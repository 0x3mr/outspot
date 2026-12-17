import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/app_loading_indicator.dart';
import '../../../core/widgets/app_state_widgets.dart';
import '../../../data/repositories/spot_provider.dart';
import '../../../data/repositories/spot_repository.dart';
import '../../../models/spot.dart';
import '../../feed/widgets/spot_feed_list.dart';

class SavedScreen extends StatefulWidget {
  const SavedScreen({super.key});

  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  late Future<List<Spot>> _savedSpots;
  int? _savedRevision;

  @override
  void initState() {
    super.initState();
    _savedSpots = _load();
  }

  Future<List<Spot>> _load() => context.read<SpotRepository>().listSavedSpots();

  Future<void> _reload() async {
    final savedSpots = _load();
    setState(() {
      _savedSpots = savedSpots;
    });
    try {
      await savedSpots;
    } catch (_) {
      // FutureBuilder displays the failure. RefreshIndicator needs completion.
    }
  }

  @override
  Widget build(BuildContext context) {
    // The tab stays alive in the shell, so reload when saves change elsewhere.
    final revision = context.select<SpotProvider?, int?>(
      (provider) => provider?.savedRevision,
    );
    if (_savedRevision != revision) {
      final isFirstBuild = _savedRevision == null;
      _savedRevision = revision;
      if (!isFirstBuild) _savedSpots = _load();
    }
    return FutureBuilder<List<Spot>>(future: _savedSpots, builder: _buildState);
  }

  Widget _buildState(BuildContext context, AsyncSnapshot<List<Spot>> snapshot) {
    if (snapshot.connectionState != ConnectionState.done) {
      return const AppLoadingIndicator(label: 'Loading saved spots');
    }
    if (snapshot.hasError) {
      return AppErrorState(
        message: 'Your saved spots could not be loaded.',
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
              child: const AppEmptyState(
                title: 'Your saved spots live here',
                message:
                    'Tap Save on any spot to keep it here. Saved spots are '
                    'only visible to you.',
                icon: Icons.bookmark_border,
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
