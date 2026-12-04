import 'package:flutter/foundation.dart';

import '../../models/spot.dart';
import 'spot_repository.dart';

class SpotProvider extends ChangeNotifier {
  SpotProvider(this._repository, {this.pageSize = 20});

  final SpotRepository _repository;
  final int pageSize;
  List<Spot> _spots = [];
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  String? _error;
  int _loadGeneration = 0;

  List<Spot> get spots => List.unmodifiable(_spots);
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _hasMore;
  String? get error => _error;

  Future<void> loadSpots() async {
    final generation = ++_loadGeneration;
    _isLoading = true;
    _isLoadingMore = false;
    _error = null;
    notifyListeners();

    try {
      final spots = await _repository.listSpots(limit: pageSize);
      if (generation == _loadGeneration) {
        _spots = spots;
        _hasMore = spots.length >= pageSize;
      }
    } catch (exception) {
      if (generation == _loadGeneration) _error = exception.toString();
    } finally {
      if (generation == _loadGeneration) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMoreSpots() async {
    if (_isLoading || _isLoadingMore || !_hasMore || _spots.isEmpty) return;
    final generation = _loadGeneration;
    _isLoadingMore = true;
    notifyListeners();

    try {
      final cursor = _spots.last.createdAt;
      final nextPage = await _repository.listSpots(
        limit: pageSize,
        before: cursor,
      );
      if (generation == _loadGeneration) {
        final existingIds = {for (final spot in _spots) spot.id};
        final uniqueNext = [
          for (final spot in nextPage)
            if (!existingIds.contains(spot.id)) spot,
        ];
        _spots = [..._spots, ...uniqueNext];
        _hasMore = nextPage.length >= pageSize;
      }
    } catch (exception) {
      if (generation == _loadGeneration) _error = exception.toString();
    } finally {
      if (generation == _loadGeneration) {
        _isLoadingMore = false;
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
    _replaceSpot(edited);
    return edited;
  }

  Future<void> deleteSpot(String id) async {
    await _repository.deleteSpot(id);
    _spots = _spots.where((spot) => spot.id != id).toList(growable: false);
    notifyListeners();
  }

  Future<Spot?> likeSpot(String id) async {
    await _repository.likeSpot(id);
    return _refreshSpot(id);
  }

  Future<Spot?> unlikeSpot(String id) async {
    await _repository.unlikeSpot(id);
    return _refreshSpot(id);
  }

  Future<void> saveSpot(String id) => _repository.saveSpot(id);

  Future<void> unsaveSpot(String id) => _repository.unsaveSpot(id);

  Future<Spot?> _refreshSpot(String id) async {
    final updated = await _repository.getSpot(id);
    if (updated != null) {
      _replaceSpot(updated);
    } else {
      await loadSpots();
    }
    return updated;
  }

  void _replaceSpot(Spot updated) {
    final index = _spots.indexWhere((spot) => spot.id == updated.id);
    if (index == -1) {
      _spots = [updated, ..._spots];
    } else {
      final copy = List<Spot>.of(_spots);
      copy[index] = updated;
      _spots = copy;
    }
    notifyListeners();
  }
}
