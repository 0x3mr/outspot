import 'package:shared_preferences/shared_preferences.dart';

import '../../models/spot_filter.dart';
import '../../models/spot_vocabulary.dart';

/// Keeps the last-used tags and budget on this device. Search text is left
/// out, so the app never reopens on an old search.
class FilterPreferences {
  const FilterPreferences(this._preferences);

  static const _tagsKey = 'filter_tags';
  static const _budgetKey = 'filter_budget';

  final SharedPreferences _preferences;

  /// Values that are no longer in the vocabulary are dropped.
  SpotFilter load() => SpotFilter(
    tags: {
      for (final tag in _preferences.getStringList(_tagsKey) ?? const [])
        ?SpotVocabulary.tagValue(tag),
    },
    budget: SpotVocabulary.budgetValue(
      _preferences.getString(_budgetKey) ?? '',
    ),
  );

  Future<void> save(SpotFilter filter) async {
    try {
      await _preferences.setStringList(_tagsKey, filter.tags.toList());
      // An empty budget loads as none.
      await _preferences.setString(_budgetKey, filter.budget ?? '');
    } catch (_) {
      // The filter still applies; it is just not remembered.
    }
  }
}
