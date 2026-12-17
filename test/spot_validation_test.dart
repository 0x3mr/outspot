import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/models/spot_validation.dart';
import 'package:outspot/models/spot_vocabulary.dart';

void main() {
  test('caption and comment limits count trimmed Unicode code points', () {
    for (final empty in ['', ' \t\n', '\u00a0']) {
      expect(SpotValidation.caption(empty), isNotNull);
      expect(SpotValidation.comment(empty), isNotNull);
    }
    expect(SpotValidation.caption(null), isNotNull);
    expect(SpotValidation.caption(' ${'🌳' * 280} '), isNull);
    expect(SpotValidation.caption('x' * 281), isNotNull);
    expect(SpotValidation.comment('🌳' * 2000), isNull);
    expect(SpotValidation.comment('x' * 2001), isNotNull);
  });

  test('pins require two finite coordinates within inclusive limits', () {
    expect(SpotValidation.validCoordinates(90, -180), isTrue);
    expect(SpotValidation.validCoordinates(-90, 180), isTrue);
    expect(SpotValidation.validCoordinates(0, 0), isTrue);
    for (final point in <(double?, double?)>[
      (null, null),
      (0, null),
      (null, 0),
      (90.01, 0),
      (0, -180.1),
      (double.nan, 0),
      (0, double.infinity),
    ]) {
      expect(SpotValidation.validCoordinates(point.$1, point.$2), isFalse);
    }
  });

  test('only unique canonical options are accepted after normalization', () {
    final tag = SpotVocabulary.tagValue(' Good For Studying ');
    final budget = SpotVocabulary.budgetValue(' Under 100 EGP ');
    expect(tag, 'good_for_studying');
    expect(budget, 'under_100_egp');
    expect(SpotValidation.validOptions([tag!], budget), isTrue);
    expect(SpotValidation.validOptions([], null), isTrue);
    expect(SpotValidation.validOptions(['quiet', 'quiet'], null), isFalse);
    expect(SpotValidation.validOptions(['unknown'], null), isFalse);
    expect(SpotValidation.validOptions(['Quiet'], 'free'), isFalse);
    expect(SpotValidation.validOptions([], 'expensive'), isFalse);
  });
}
