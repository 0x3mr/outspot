import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../data/repositories/spot_provider.dart';
import '../../../models/spot_filter.dart';
import '../../../models/spot_vocabulary.dart';
import 'spot_filter_sheet.dart';

/// Search field, filter button, and active-filter chips that drive
/// [SpotProvider.filter], so the feed and the map always show the same
/// results.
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

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSearchRow(provider, optionCount),
        if (!filter.isEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          _ActiveFilters(filter: filter, provider: provider),
        ],
      ],
    );
  }

  Widget _buildSearchRow(SpotProvider provider, int optionCount) {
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
            style: IconButton.styleFrom(minimumSize: const Size.square(48)),
            tooltip: 'Filters',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => _openFilters(provider),
          ),
        ),
      ],
    );
  }
}

class _ActiveFilters extends StatelessWidget {
  const _ActiveFilters({required this.filter, required this.provider});

  final SpotFilter filter;
  final SpotProvider provider;

  @override
  Widget build(BuildContext context) {
    final term = filter.searchTerm;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          if (term.isNotEmpty)
            _chip(
              '"$term"',
              () => provider.applyFilter(filter.copyWith(query: '')),
            ),
          for (final tag in filter.tags)
            _chip(
              SpotVocabulary.tagLabel(tag),
              () => provider.applyFilter(
                filter.copyWith(tags: {...filter.tags}..remove(tag)),
              ),
            ),
          if (filter.budget != null)
            _chip(
              SpotVocabulary.budgetLabel(filter.budget!),
              () => provider.applyFilter(filter.copyWith(clearBudget: true)),
            ),
          TextButton(
            onPressed: provider.clearFilter,
            child: const Text('Clear all'),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, VoidCallback onDeleted) => Padding(
    padding: const EdgeInsets.only(right: AppSpacing.xs),
    child: InputChip(
      label: Text(label),
      onDeleted: onDeleted,
      deleteButtonTooltipMessage: 'Remove $label',
    ),
  );
}
