import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_loading_indicator.dart';
import '../../../core/widgets/app_state_widgets.dart';
import '../../../data/repositories/spot_provider.dart';
import '../../search/widgets/spot_filter_bar.dart';
import '../widgets/spot_feed_list.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<SpotProvider>().loadSpots();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SpotProvider>();
    final horizontal = AppSpacing.pageFor(MediaQuery.sizeOf(context).width);
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            horizontal.left,
            AppSpacing.md,
            horizontal.right,
            0,
          ),
          child: const SpotFilterBar(),
        ),
        // Keeps a refresh visible while existing results stay on screen.
        SizedBox(
          height: 4,
          child: provider.isLoading && provider.spots.isNotEmpty
              ? const LinearProgressIndicator()
              : null,
        ),
        Expanded(child: _buildResults(context, provider)),
      ],
    );
  }

  Widget _buildResults(BuildContext context, SpotProvider provider) {
    if (provider.isLoading && provider.spots.isEmpty) {
      return const AppLoadingIndicator(label: 'Loading spots');
    }
    if (provider.error != null && provider.spots.isEmpty) {
      return AppErrorState(
        message: 'Your spots could not be loaded.',
        onRetry: () => context.read<SpotProvider>().loadSpots(),
      );
    }
    if (provider.spots.isEmpty && !provider.filter.isEmpty) {
      return AppEmptyState(
        title: 'No matching spots',
        message:
            'Nothing matches your search and filters. Remove one or clear '
            'them all to see every spot.',
        icon: Icons.search_off_rounded,
        actionLabel: 'Clear filters',
        onAction: () => context.read<SpotProvider>().clearFilter(),
      );
    }
    return SpotFeedList(
      spots: provider.spots,
      hasMore: provider.hasMore,
      isLoadingMore: provider.isLoadingMore,
      onRefresh: () => context.read<SpotProvider>().loadSpots(),
      onLoadMore: () => context.read<SpotProvider>().loadMoreSpots(),
    );
  }
}
