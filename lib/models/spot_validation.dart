import 'spot_vocabulary.dart';

abstract final class SpotValidation {
  static const maxCaption = 280;
  static const maxComment = 2000;

  static String? caption(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Add a caption for your spot';
    if (text.runes.length > maxCaption) {
      return 'Caption exceeds $maxCaption characters';
    }
    return null;
  }

  static String? comment(String value) {
    final text = value.trim();
    if (text.isEmpty) return 'Enter a comment before sending.';
    if (text.runes.length > maxComment) {
      return 'Comment exceeds $maxComment characters.';
    }
    return null;
  }

  static bool validCoordinates(double? latitude, double? longitude) =>
      latitude != null &&
      latitude.abs() <= 90 &&
      longitude != null &&
      longitude.abs() <= 180;

  static bool validOptions(List<String> tags, String? budget) =>
      tags.toSet().length == tags.length &&
      tags.every((tag) => SpotVocabulary.tagValue(tag) == tag) &&
      (budget == null || SpotVocabulary.budgetValue(budget) == budget);
}
