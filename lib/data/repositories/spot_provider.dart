import 'package:flutter/foundation.dart';

import '../../models/spot.dart';
import 'spot_repository.dart';

class SpotProvider extends ChangeNotifier {
  SpotProvider(this._repository);

  final SpotRepository _repository;
  List<Spot> _spots = [];
  bool _isLoading = false;
  String? _error;
  int _loadGeneration = 0;

  List<Spot> get spots => List.unmodifiable(_spots);
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadSpots() async {
    final generation = ++_loadGeneration;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final spots = await _repository.listSpots();
      if (generation == _loadGeneration) _spots = spots;
    } catch (exception) {
      if (generation == _loadGeneration) _error = exception.toString();
    } finally {
      if (generation == _loadGeneration) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<Spot> createSpot(Spot spot) async {
    final created = await _repository.createSpot(spot);
    await loadSpots();
    return created;
  }

  Future<Spot> editSpot(Spot spot) async {
    final edited = await _repository.editSpot(spot);
    await loadSpots();
    return edited;
  }

  Future<void> deleteSpot(String id) async {
    await _repository.deleteSpot(id);
    _spots = _spots.where((spot) => spot.id != id).toList(growable: false);
    notifyListeners();
  }

  Future<void> likeSpot(String id) async {
    await _repository.likeSpot(id);
    await loadSpots();
  }

  Future<void> unlikeSpot(String id) async {
    await _repository.unlikeSpot(id);
    await loadSpots();
  }

  Future<void> saveSpot(String id) => _repository.saveSpot(id);

  Future<void> unsaveSpot(String id) => _repository.unsaveSpot(id);
}
