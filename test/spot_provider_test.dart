import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/data/repositories/mock_spot_repository.dart';
import 'package:outspot/data/repositories/spot_provider.dart';
import 'package:outspot/models/spot.dart';
import 'package:outspot/models/spot_filter.dart';

void main() {
  test(
    'repository failures are exposed instead of presented as an empty feed',
    () async {
      final provider = SpotProvider(_FailingSpotRepository());
      await provider.loadSpots();

      expect(provider.spots, isEmpty);
      expect(provider.error, contains('offline'));
      expect(provider.isLoading, isFalse);
      provider.dispose();
    },
  );

  test(
    'loadSpots and loadMoreSpots paginate newest-first without duplicates',
    () async {
      final provider = SpotProvider(MockSpotRepository(), pageSize: 4);
      await provider.loadSpots();

      expect(provider.spots.length, 4);
      expect(provider.hasMore, isTrue);

      await provider.loadMoreSpots();
      expect(provider.spots.length, 6);
      expect(provider.hasMore, isFalse);
      expect(provider.spots.map((s) => s.id).toSet().length, 6);
      provider.dispose();
    },
  );
}

class _FailingSpotRepository extends MockSpotRepository {
  @override
  Future<List<Spot>> listSpots({
    int limit = 20,
    DateTime? before,
    SpotFilter filter = SpotFilter.none,
  }) async => throw StateError('offline');
}
