import 'package:flutter/material.dart';

import '../../../core/navigation/app_routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_state_widgets.dart';
import '../../../models/spot.dart';
import 'spot_card.dart';

class SpotFeedList extends StatelessWidget {
  const SpotFeedList({
    super.key,
    required this.spots,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.onRefresh,
    this.onLoadMore,
  });

  final List<Spot> spots;
  final bool hasMore;
  final bool isLoadingMore;
  final Future<void> Function()? onRefresh;
  final VoidCallback? onLoadMore;

  @override
  Widget build(BuildContext context) {
    if (spots.isEmpty) {
      const empty = AppEmptyState(
        title: 'No spots yet',
        message: 'Check back later or create the first spot in your area.',
        icon: Icons.place_outlined,
      );
      if (onRefresh == null) return empty;
      // Scrollable so an empty feed can still be pulled to refresh.
      return RefreshIndicator(
        onRefresh: onRefresh!,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: empty,
            ),
          ),
        ),
      );
    }

    final showFooter = hasMore && onLoadMore != null;
    final list = ListView.builder(
      padding: AppSpacing.pageFor(MediaQuery.sizeOf(context).width),
      itemCount: spots.length + (showFooter ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == spots.length) {
          if (isLoadingMore) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Center(
              child: OutlinedButton(
                onPressed: onLoadMore,
                child: const Text('Load more spots'),
              ),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: SpotCard(
            spot: spots[index],
            onTap: () => Navigator.pushNamed(
              context,
              AppRoutes.spotDetail,
              arguments: spots[index],
            ),
          ),
        );
      },
    );

    if (onRefresh == null) return list;
    return RefreshIndicator(onRefresh: onRefresh!, child: list);
  }
}
