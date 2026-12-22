import 'package:flutter/foundation.dart';

import '../../models/spot.dart';
import '../../models/spot_filter.dart';
import 'spot_repository.dart';

class SpotProvider extends ChangeNotifier {
  SpotProvider(
    this._repository, {
    this.pageSize = 20,
    SpotFilter filter = SpotFilter.none,
    this.onFilterChanged,
  }) : _filter = filter;

  final SpotRepository _repository;
  final int pageSize;

  /// Called with each newly applied filter, for example to store it.
  final ValueChanged<SpotFilter>? onFilterChanged;
  List<Spot> _spots = [];
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  String? _error;
  SpotFilter _filter;
  int _loadGeneration = 0;
  Future<void>? _currentLoad;
  int _successfulLoads = 0;
  int get successfulLoads => _successfulLoads;
  int _savedRevision = 0;
  int _postsRevision = 0;

  List<Spot> get spots => List.unmodifiable(_spots);
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _hasMore;
  String? get error => _error;

  /// Changes whenever a save, unsave, edit, or delete may have changed the
  /// signed-in user's saved spots, so the Saved tab knows to reload.
  int get savedRevision => _savedRevision;

  /// Bumped after a spot is created, edited, deleted, liked or unliked, so
  /// views with their own lists (the profile) know to reload.
  int get postsRevision => _postsRevision;

  /// The active search and filters, shared by the feed and the map.
  SpotFilter get filter => _filter;

  /// Replaces the active filter and reloads from the first page. Results from
  /// the previous filter are dropped so they are never shown under the new one.
  Future<void> applyFilter(SpotFilter filter) {
    if (filter == _filter) return Future.value();
    _filter = filter;
    onFilterChanged?.call(filter);
    _spots = [];
    _hasMore = true;
    return loadSpots();
  }

  Future<void> clearFilter() => applyFilter(SpotFilter.none);

  /// For pull to refresh and Retry: joins a load that is already running
  /// instead of requesting the same page again.
  Future<void> refresh() => _currentLoad ?? loadSpots();

  /// Always starts a new load. Results of an older one are dropped.
  Future<void> loadSpots() {
    late final Future<void> load;
    load = _load().whenComplete(() {
      if (identical(_currentLoad, load)) _currentLoad = null;
    });
    return _currentLoad = load;
  }

  Future<void> _load() async {
    final generation = ++_loadGeneration;
    _isLoading = true;
    _isLoadingMore = false;
    _error = null;
    notifyListeners();

    try {
      final spots = await _repository.listSpots(
        limit: pageSize,
        filter: _filter,
      );
      if (generation == _loadGeneration) {
        _successfulLoads++;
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

  Future<void> loadMoreSpots() => _loadMore(pageSize);

  /// Loads the remaining matching spots in one request, until [max] are held.
  Future<void> loadUpTo(int max) async {
    if (_spots.length < max) await _loadMore(max - _spots.length);
  }

  Future<void> _loadMore(int count) async {
    if (_isLoading || _isLoadingMore || !_hasMore || _spots.isEmpty) return;
    final generation = _loadGeneration;
    _isLoadingMore = true;
    notifyListeners();

    try {
      final cursor = _spots.last.createdAt;
      final nextPage = await _repository.listSpots(
        limit: count,
        before: cursor,
        filter: _filter,
      );
      if (generation == _loadGeneration) {
        final existingIds = {for (final spot in _spots) spot.id};
        final uniqueNext = [
          for (final spot in nextPage)
            if (!existingIds.contains(spot.id)) spot,
        ];
        _spots = [..._spots, ...uniqueNext];
        _hasMore = nextPage.length >= count;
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
    _postsRevision++;
    await loadSpots();
    return created;
  }

  Future<Spot> editSpot(Spot spot) async {
    final edited = await _repository.editSpot(spot);
    _savedRevision++;
    _postsRevision++;
    _replaceSpot(edited);
    return edited;
  }

  Future<void> deleteSpot(String id) async {
    await _repository.deleteSpot(id);
    _savedRevision++;
    _postsRevision++;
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

  Future<void> saveSpot(String id) async {
    await _repository.saveSpot(id);
    _markSavedChanged(id, true);
  }

  Future<void> unsaveSpot(String id) async {
    await _repository.unsaveSpot(id);
    _markSavedChanged(id, false);
  }

  void _markSavedChanged(String id, bool saved) {
    _spots = [
      for (final spot in _spots)
        if (spot.id == id) spot.withSaved(saved) else spot,
    ];
    _savedRevision++;
    notifyListeners();
  }

  Future<Spot?> _refreshSpot(String id) async {
    _postsRevision++;
    notifyListeners();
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
    if (!_filter.matches(updated)) {
      if (index == -1) return;
      _spots = [..._spots]..removeAt(index);
    } else if (index == -1) {
      _spots = [updated, ..._spots];
    } else {
      final copy = List<Spot>.of(_spots);
      copy[index] = updated;
      _spots = copy;
    }
    notifyListeners();
  }
}
