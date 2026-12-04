import 'package:flutter/material.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_tag_chip.dart';
import '../../../models/spot_filter.dart';
import '../../../models/spot_vocabulary.dart';

/// Bottom sheet for choosing tags and one budget. Pops the chosen
/// [SpotFilter]; dismissing it leaves the active filter unchanged.
class SpotFilterSheet extends StatefulWidget {
  const SpotFilterSheet({super.key, required this.initial});

  final SpotFilter initial;

  @override
  State<SpotFilterSheet> createState() => _SpotFilterSheetState();
}

class _SpotFilterSheetState extends State<SpotFilterSheet> {
  late final Set<String> _tags = {...widget.initial.tags};
  late String? _budget = widget.initial.budget;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Filter spots', style: textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            Text('Tags', style: textTheme.titleMedium),
            Text(
              'Spots must have every selected tag.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final tag in SpotVocabulary.tags)
                  AppTagChip(
                    label: tag.label,
                    selected: _tags.contains(tag.value),
                    onSelected: (selected) => setState(() {
                      if (selected) {
                        _tags.add(tag.value);
                      } else {
                        _tags.remove(tag.value);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text('Budget', style: textTheme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final budget in SpotVocabulary.budgets)
                  ChoiceChip(
                    label: Text(budget.label),
                    selected: _budget == budget.value,
                    onSelected: (selected) => setState(
                      () => _budget = selected ? budget.value : null,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Clear filters',
                    style: AppButtonStyle.secondary,
                    onPressed: () => Navigator.pop(
                      context,
                      SpotFilter(query: widget.initial.query),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppButton(
                    label: 'Show results',
                    onPressed: () => Navigator.pop(
                      context,
                      SpotFilter(
                        tags: _tags,
                        budget: _budget,
                        query: widget.initial.query,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
