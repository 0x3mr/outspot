import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/data/repositories/mock_spot_repository.dart';
import 'package:outspot/data/repositories/spot_provider.dart';
import 'package:outspot/models/spot.dart';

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
}

class _FailingSpotRepository extends MockSpotRepository {
  @override
  Future<List<Spot>> listSpots() async => throw StateError('offline');
}
