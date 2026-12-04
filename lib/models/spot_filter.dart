import 'spot.dart';

/// Search and filter state shared by the feed and the map.
///
/// A spot matches when it has every selected tag, the selected budget (if
/// any), and [query] appears in its caption or place name (case-insensitive).
class SpotFilter {
  const SpotFilter({this.tags = const {}, this.budget, this.query = ''});

  static const none = SpotFilter();

  /// Stored [SpotVocabulary] tag values.
  final Set<String> tags;

  /// A stored [SpotVocabulary] budget value.
  final String? budget;

  final String query;

  /// [query] reduced to letters, digits, and single spaces, so it is safe to
  /// embed in a backend text-match pattern.
  String get searchTerm => query
      .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  bool get isEmpty => tags.isEmpty && budget == null && searchTerm.isEmpty;

  int get activeCount =>
      tags.length + (budget == null ? 0 : 1) + (searchTerm.isEmpty ? 0 : 1);

  SpotFilter copyWith({
    Set<String>? tags,
    String? budget,
    bool clearBudget = false,
    String? query,
  }) => SpotFilter(
    tags: tags ?? this.tags,
    budget: clearBudget ? null : budget ?? this.budget,
    query: query ?? this.query,
  );

  bool matches(Spot spot) {
    if (!spot.tags.toSet().containsAll(tags)) return false;
    if (budget != null && spot.budgetLabel != budget) return false;
    final term = searchTerm.toLowerCase();
    if (term.isEmpty) return true;
    return spot.caption.toLowerCase().contains(term) ||
        (spot.placeName?.toLowerCase().contains(term) ?? false);
  }

  @override
  bool operator ==(Object other) =>
      other is SpotFilter &&
      other.budget == budget &&
      other.searchTerm == searchTerm &&
      other.tags.length == tags.length &&
      other.tags.containsAll(tags);

  @override
  int get hashCode =>
      Object.hash(budget, searchTerm, Object.hashAllUnordered(tags));
}
