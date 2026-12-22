import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/data/preferences/filter_preferences.dart';
import 'package:outspot/data/repositories/mock_spot_repository.dart';
import 'package:outspot/data/repositories/spot_provider.dart';
import 'package:outspot/models/spot_filter.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('the last-used filter is restored, without its search text', () async {
    SharedPreferences.setMockInitialValues({});
    final store = FilterPreferences(await SharedPreferences.getInstance());
    expect(store.load(), SpotFilter.none);

    final provider = SpotProvider(
      MockSpotRepository(),
      onFilterChanged: store.save,
    );
    addTearDown(provider.dispose);
    await provider.applyFilter(
      const SpotFilter(tags: {'quiet'}, budget: 'free', query: 'garden'),
    );
    const remembered = SpotFilter(tags: {'quiet'}, budget: 'free');
    expect(store.load(), remembered);

    final restarted = SpotProvider(MockSpotRepository(), filter: store.load());
    addTearDown(restarted.dispose);
    await restarted.loadSpots();
    expect(restarted.filter, remembered);
    expect(restarted.spots.every(remembered.matches), isTrue);

    await provider.clearFilter();
    expect(store.load(), SpotFilter.none);
  });

  test('stored values outside the vocabulary are dropped', () async {
    SharedPreferences.setMockInitialValues({
      'filter_tags': ['quiet', 'retired_tag'],
      'filter_budget': 'retired_budget',
    });
    final store = FilterPreferences(await SharedPreferences.getInstance());
    expect(store.load(), const SpotFilter(tags: {'quiet'}));
  });
}
