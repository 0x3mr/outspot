import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../data/repositories/spot_provider.dart';
import '../../../models/spot_filter.dart';
import 'spot_filter_sheet.dart';

/// Search field and filter button that drive [SpotProvider.filter], so the
/// feed and the map always show the same results.
class SpotFilterBar extends StatefulWidget {
  const SpotFilterBar({super.key});

  @override
  State<SpotFilterBar> createState() => _SpotFilterBarState();
}

class _SpotFilterBarState extends State<SpotFilterBar> {
  final _queryController = TextEditingController();
  String _appliedQuery = '';

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  void _search(SpotProvider provider, String query) {
    FocusScope.of(context).unfocus();
    provider.applyFilter(provider.filter.copyWith(query: query));
  }

  Future<void> _openFilters(SpotProvider provider) async {
    final result = await showModalBottomSheet<SpotFilter>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => SpotFilterSheet(initial: provider.filter),
    );
    if (result != null && mounted) {
      provider.applyFilter(result.copyWith(query: _queryController.text));
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SpotProvider>();
    final filter = provider.filter;
    // Keep the field in step when the query changes elsewhere (the other tab
    // or "Clear all").
    if (filter.query != _appliedQuery) {
      _appliedQuery = filter.query;
      _queryController.text = filter.query;
    }
    final optionCount = filter.tags.length + (filter.budget == null ? 0 : 1);

    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _queryController,
            textInputAction: TextInputAction.search,
            onSubmitted: (value) => _search(provider, value),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search places or captions',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _queryController.text.isEmpty
                  ? null
                  : ExcludeFocusTraversal(
                      child: IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _queryController.clear();
                          _search(provider, '');
                        },
                      ),
                    ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Badge(
          isLabelVisible: optionCount > 0,
          label: Text('$optionCount'),
          child: IconButton.filledTonal(
            tooltip: 'Filters',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => _openFilters(provider),
          ),
        ),
      ],
    );
  }
}
