/// A selectable tag or budget: [value] is stored in the database and used
/// by filters; [label] is shown in the UI.
class SpotOption {
  const SpotOption(this.value, this.label);

  final String value;
  final String label;
}

/// The single source of tag and budget values for the composer, the edit
/// dialog, filters, and display.
abstract final class SpotVocabulary {
  static const List<SpotOption> tags = [
    SpotOption('peaceful', 'Peaceful'),
    SpotOption('good_for_studying', 'Good for studying'),
    SpotOption('affordable', 'Affordable'),
    SpotOption('outdoor', 'Outdoor'),
    SpotOption('quiet', 'Quiet'),
  ];

  static const List<SpotOption> budgets = [
    SpotOption('free', 'Free'),
    SpotOption('under_100_egp', 'Under 100 EGP'),
    SpotOption('100_300_egp', '100–300 EGP'),
    SpotOption('300_plus_egp', '300+ EGP'),
  ];

  static const String noBudgetLabel = 'Not specified';

  /// Display text for a stored tag. Values outside the vocabulary (older
  /// free-text rows) are shown as stored.
  static String tagLabel(String value) => _find(tags, value)?.label ?? value;

  static String budgetLabel(String value) =>
      _find(budgets, value)?.label ?? value;

  /// The stored value for [raw], accepting either a value or a label so that
  /// rows saved with labels map onto the vocabulary. Null if unknown.
  static String? tagValue(String raw) => _find(tags, raw)?.value;

  static String? budgetValue(String raw) => _find(budgets, raw)?.value;

  static SpotOption? _find(List<SpotOption> options, String raw) {
    final key = raw.trim().toLowerCase();
    for (final option in options) {
      if (option.value == key || option.label.toLowerCase() == key) {
        return option;
      }
    }
    return null;
  }
}
