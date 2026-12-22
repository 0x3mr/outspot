import 'dart:typed_data';

import '../../models/comment.dart';
import '../../models/spot.dart';
import '../../models/spot_filter.dart';

/// The most records that Profile, Saved, Liked and a spot's comments load at once.
/// The feed pages instead.
const maxListedRecords = 100;

/// [loaded] as text, with a `+` when the list was cut at [maxListedRecords].
String cappedCount(int loaded) =>
    loaded < maxListedRecords ? '$loaded' : '$maxListedRecords+';

abstract class SpotRepository {
  /// Newest first. [filter] narrows results on the backend; pages from
  /// [before] use the same filter.
  Future<List<Spot>> listSpots({
    int limit = 20,
    DateTime? before,
    SpotFilter filter = SpotFilter.none,
  });

  /// The newest [maxListedRecords] spots by [authorId], regardless of the feed
  /// filter.
  Future<List<Spot>> listSpotsByAuthor(String authorId);

  Future<Spot?> getSpot(String id);

  Future<String> uploadSpotPhoto({
    required Uint8List bytes,
    required String fileName,
  });

  Future<void> deleteSpotPhoto(String photoUrl);

  Future<Spot> createSpot(Spot spot);

  Future<Spot> editSpot(Spot spot);

  Future<void> deleteSpot(String id);

  Future<bool> isSpotLiked(String spotId);

  Future<void> likeSpot(String id);

  Future<void> unlikeSpot(String id);

  Future<bool> isSpotSaved(String spotId);

  Future<void> saveSpot(String id);

  Future<void> unsaveSpot(String id);

  /// The newest [maxListedRecords] spots that the signed-in user saved.
  Future<List<Spot>> listSavedSpots();

  /// The [maxListedRecords] spots that the signed-in user liked most recently.
  Future<List<Spot>> listLikedSpots();

  /// The latest [maxListedRecords] comments, oldest first.
  Future<List<Comment>> listComments(String spotId);

  Future<Comment> addComment(Comment comment);

  Future<void> deleteComment(String id);
}

/// A response was lost and the row may already refer to the uploaded file.
class PublishUnconfirmed implements Exception {
  const PublishUnconfirmed();
}
