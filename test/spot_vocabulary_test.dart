import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/data/fixtures/sample_data.dart';
import 'package:outspot/models/spot_vocabulary.dart';

void main() {
  test('values and labels are unique', () {
    for (final options in [SpotVocabulary.tags, SpotVocabulary.budgets]) {
      expect(options.map((o) => o.value).toSet(), hasLength(options.length));
      expect(options.map((o) => o.label).toSet(), hasLength(options.length));
    }
  });

  test('maps stored values to labels and keeps unknown values as stored', () {
    expect(SpotVocabulary.tagLabel('good_for_studying'), 'Good for studying');
    expect(SpotVocabulary.budgetLabel('100_300_egp'), '100–300 EGP');
    expect(SpotVocabulary.tagLabel('rooftop'), 'rooftop');
    expect(SpotVocabulary.budgetLabel(r'$$'), r'$$');
  });

  test('normalizes values and legacy labels to stored values', () {
    expect(SpotVocabulary.tagValue('quiet'), 'quiet');
    expect(SpotVocabulary.tagValue('Good for studying'), 'good_for_studying');
    expect(SpotVocabulary.budgetValue('Under 100 EGP'), 'under_100_egp');
    expect(SpotVocabulary.tagValue('rooftop'), isNull);
    expect(SpotVocabulary.budgetValue('Not specified'), isNull);
  });

  test('sample data only uses vocabulary values', () {
    final tagValues = SpotVocabulary.tags.map((o) => o.value).toSet();
    final budgetValues = SpotVocabulary.budgets.map((o) => o.value).toSet();
    for (final spot in sampleSpots) {
      expect(tagValues, containsAll(spot.tags), reason: spot.id);
      if (spot.budgetLabel != null) {
        expect(budgetValues, contains(spot.budgetLabel), reason: spot.id);
      }
    }
  });
}
