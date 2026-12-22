import 'dart:typed_data';

import '../../models/comment.dart';
import '../../models/spot.dart';
import '../../models/spot_filter.dart';
import '../fixtures/sample_data.dart';
import 'spot_repository.dart';

class MockSpotRepository implements SpotRepository {
  MockSpotRepository({Set<String>? savedSpotIds})
    : _savedSpotIds = {...(savedSpotIds ?? sampleSavedSpotIds)};

  final List<Spot> _spots = List.of(sampleSpots);
  final List<Comment> _comments = List.of(sampleComments);
  final Set<String> _likedSpotIds = {};
  final Set<String> _savedSpotIds;

  @override
  Future<List<Spot>> listSpots({
    int limit = 20,
    DateTime? before,
    SpotFilter filter = SpotFilter.none,
  }) async {
    final filtered = _newestFirst(_spots).where(
      (spot) =>
          (before == null || spot.createdAt.isBefore(before)) &&
          filter.matches(spot),
    );
    return List.unmodifiable(filtered.take(limit).map(_withSaved));
  }

  @override
  Future<List<Spot>> listSpotsByAuthor(String authorId) async =>
      List.unmodifiable(
        _newestFirst(
          _spots,
        ).where((spot) => spot.author.id == authorId).map(_withSaved),
      );

  @override
  Future<List<Spot>> listSavedSpots() async => _newestFirst(
    _spots.where((spot) => _savedSpotIds.contains(spot.id)).map(_withSaved),
  );

  @override
  Future<List<Spot>> listLikedSpots() async => [
    for (final id in _likedSpotIds.toList().reversed)
      for (final spot in _spots)
        if (spot.id == id) _withSaved(spot),
  ];

  Spot _withSaved(Spot spot) => spot.withSaved(_savedSpotIds.contains(spot.id));

  List<Spot> _newestFirst(Iterable<Spot> spots) => List.unmodifiable(
    List<Spot>.of(spots)..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
  );

  @override
  Future<Spot?> getSpot(String id) async {
    for (final spot in _spots) {
      if (spot.id == id) return _withSaved(spot);
    }
    return null;
  }

  @override
  Future<String> uploadSpotPhoto({
    required Uint8List bytes,
    required String fileName,
  }) async {
    if (bytes.length > 10 * 1024 * 1024) {
      throw StateError('Photo must be 10 MB or smaller.');
    }
    return 'https://mock.outspot.local/spot-images/${DateTime.now().microsecondsSinceEpoch}_$fileName';
  }

  @override
  Future<void> deleteSpotPhoto(String photoUrl) async {}

  @override
  Future<Spot> createSpot(Spot spot) async {
    _spots.add(spot);
    return spot;
  }

  @override
  Future<Spot> editSpot(Spot spot) async {
    final index = _spots.indexWhere((item) => item.id == spot.id);
    if (index == -1) throw StateError('Spot not found: ${spot.id}');
    _spots[index] = spot;
    return _withSaved(spot);
  }

  @override
  Future<void> deleteSpot(String id) async {
    _spots.removeWhere((spot) => spot.id == id);
  }

  @override
  Future<bool> isSpotLiked(String spotId) async =>
      _likedSpotIds.contains(spotId);

  @override
  Future<void> likeSpot(String id) async {
    if (_likedSpotIds.add(id)) {
      _adjustLikeCount(id, 1);
    }
  }

  @override
  Future<void> unlikeSpot(String id) async {
    if (_likedSpotIds.remove(id)) {
      _adjustLikeCount(id, -1);
    }
  }

  @override
  Future<bool> isSpotSaved(String spotId) async =>
      _savedSpotIds.contains(spotId);

  @override
  Future<void> saveSpot(String id) async {
    _savedSpotIds.add(id);
  }

  @override
  Future<void> unsaveSpot(String id) async {
    _savedSpotIds.remove(id);
  }

  @override
  Future<List<Comment>> listComments(String spotId) async {
    final matching =
        _comments.where((comment) => comment.spotId == spotId).toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return List.unmodifiable(matching);
  }

  @override
  Future<Comment> addComment(Comment comment) async {
    _comments.add(comment);
    return comment;
  }

  @override
  Future<void> deleteComment(String id) async {
    _comments.removeWhere((comment) => comment.id == id);
  }

  void _adjustLikeCount(String id, int delta) {
    final index = _spots.indexWhere((spot) => spot.id == id);
    if (index == -1) return;
    final current = _spots[index];
    final nextCount = ((current.likeCount ?? 0) + delta).clamp(0, 1 << 30);
    _spots[index] = Spot(
      id: current.id,
      author: current.author,
      caption: current.caption,
      createdAt: current.createdAt,
      placeName: current.placeName,
      latitude: current.latitude,
      longitude: current.longitude,
      photoReference: current.photoReference,
      tags: current.tags,
      budgetLabel: current.budgetLabel,
      likeCount: nextCount,
    );
  }
}
