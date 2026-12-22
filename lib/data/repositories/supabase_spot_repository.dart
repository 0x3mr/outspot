import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/comment.dart';
import '../../models/spot.dart';
import '../../models/spot_filter.dart';
import 'image_storage.dart';
import 'spot_repository.dart';

class SupabaseSpotRepository implements SpotRepository {
  SupabaseSpotRepository(this._client);

  final SupabaseClient _client;
  late final _photos = ImageStorage(
    _client,
    bucket: 'spot-images',
    maxMegabytes: 10,
  );

  // RLS exposes only this account's saves. Guests lack SELECT on saved_spots.
  String get _spotSelection =>
      '*, author:profiles!spots_author_id_fkey(*), likes:spot_likes(count)'
      "${_client.auth.currentUser == null ? '' : ', saved_spots(spot_id)'}";
  static const _commentSelection =
      '*, author:profiles!comments_author_id_fkey(*)';

  @override
  Future<List<Spot>> listSpots({
    int limit = 20,
    DateTime? before,
    SpotFilter filter = SpotFilter.none,
  }) async {
    var query = _client.from('spots').select(_spotSelection);
    if (filter.tags.isNotEmpty) {
      query = query.contains('tags', filter.tags.toList());
    }
    if (filter.budget != null) {
      query = query.eq('budget_label', filter.budget!);
    }
    final term = filter.searchTerm;
    if (term.isNotEmpty) {
      query = query.or('caption.ilike.%$term%,place_name.ilike.%$term%');
    }
    if (before != null) {
      query = query.lt('created_at', before.toUtc().toIso8601String());
    }
    final rows = await query.order('created_at', ascending: false).limit(limit);
    return rows.map((row) => Spot.fromMap(row)).toList(growable: false);
  }

  @override
  Future<List<Spot>> listSpotsByAuthor(String authorId) async {
    final rows = await _client
        .from('spots')
        .select(_spotSelection)
        .eq('author_id', authorId)
        .order('created_at', ascending: false)
        .limit(maxListedRecords);
    return rows.map((row) => Spot.fromMap(row)).toList(growable: false);
  }

  @override
  Future<Spot?> getSpot(String id) async {
    final row = await _client
        .from('spots')
        .select(_spotSelection)
        .eq('id', id)
        .maybeSingle();
    return row == null ? null : Spot.fromMap(row);
  }

  @override
  Future<String> uploadSpotPhoto({
    required Uint8List bytes,
    required String fileName,
  }) => _photos.upload(bytes: bytes, fileName: fileName);

  @override
  Future<void> deleteSpotPhoto(String photoUrl) => _photos.delete(photoUrl);

  @override
  Future<Spot> createSpot(Spot spot) async {
    if (spot.photoReference != null &&
        _photos.ownPath(spot.photoReference) == null) {
      throw StateError('Invalid spot photo.');
    }
    final owner = _requireUserId();
    try {
      return Spot.fromMap(
        await _insertOnce(
          'spots',
          spot.id,
          owner,
          spot.toMap(),
          _spotSelection,
        ),
      );
    } on PostgrestException catch (error) {
      // Only a definite database rejection makes immediate photo removal safe.
      if (error.code?.startsWith('23') == true || error.code == '42501') {
        rethrow;
      }
      throw const PublishUnconfirmed();
    } catch (_) {
      throw const PublishUnconfirmed();
    }
  }

  // The draft id stays fixed across retries. A lost response can therefore
  // be recovered without creating a second spot or comment.
  Future<Map<String, dynamic>> _insertOnce(
    String table,
    String key,
    String owner,
    Map<String, dynamic> data,
    String selection,
  ) async {
    final inserted = await _client
        .from(table)
        .upsert(
          {...data, 'author_id': owner, 'request_key': key},
          onConflict: 'author_id,request_key',
          ignoreDuplicates: true,
        )
        .select(selection);
    if (inserted.isNotEmpty) return inserted.single;
    return _client
        .from(table)
        .select(selection)
        .eq('author_id', owner)
        .eq('request_key', key)
        .single();
  }

  @override
  Future<Spot> editSpot(Spot spot) async {
    final changes = spot.toMap()..remove('author_id');
    final row = await _client
        .from('spots')
        .update(changes)
        .eq('id', spot.id)
        .select(_spotSelection)
        .maybeSingle();
    if (row == null) {
      throw StateError('Spot not found or not editable: ${spot.id}');
    }
    return Spot.fromMap(row);
  }

  @override
  Future<void> deleteSpot(String id) async {
    final existing = await _client
        .from('spots')
        .select('photo_reference')
        .eq('id', id)
        .maybeSingle();
    // Row-level security turns a delete of someone else's (or an already
    // removed) spot into a silent no-op, so check that a row went away
    // before cleaning up its photo.
    final deleted = await _client
        .from('spots')
        .delete()
        .eq('id', id)
        .select('id');
    if (deleted.isEmpty) {
      throw StateError('Spot $id was not deleted.');
    }
    try {
      await _photos.delete(existing?['photo_reference'] as String?);
    } catch (_) {
      // Best-effort cleanup; the spot row is already deleted.
    }
  }

  @override
  Future<bool> isSpotLiked(String spotId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return false;
    final row = await _client
        .from('spot_likes')
        .select('spot_id')
        .eq('spot_id', spotId)
        .eq('user_id', userId)
        .maybeSingle();
    return row != null;
  }

  @override
  Future<void> likeSpot(String id) async {
    final userId = _requireUserId();
    await _client
        .from('spot_likes')
        .upsert(
          {'spot_id': id, 'user_id': userId},
          onConflict: 'spot_id,user_id',
          ignoreDuplicates: true,
        );
  }

  @override
  Future<void> unlikeSpot(String id) async {
    final userId = _requireUserId();
    await _client
        .from('spot_likes')
        .delete()
        .eq('spot_id', id)
        .eq('user_id', userId);
  }

  @override
  Future<bool> isSpotSaved(String spotId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return false;
    final row = await _client
        .from('saved_spots')
        .select('spot_id')
        .eq('spot_id', spotId)
        .eq('user_id', userId)
        .maybeSingle();
    return row != null;
  }

  @override
  Future<void> saveSpot(String id) async {
    final userId = _requireUserId();
    await _client
        .from('saved_spots')
        .upsert(
          {'spot_id': id, 'user_id': userId},
          onConflict: 'spot_id,user_id',
          ignoreDuplicates: true,
        );
  }

  @override
  Future<void> unsaveSpot(String id) async {
    final userId = _requireUserId();
    await _client
        .from('saved_spots')
        .delete()
        .eq('spot_id', id)
        .eq('user_id', userId);
  }

  @override
  Future<List<Spot>> listSavedSpots() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return const [];

    // The inner join keeps only saved spots, so one bounded query replaces a
    // list of ids that would outgrow the request URL.
    final rows = await _client
        .from('spots')
        .select(
          _spotSelection.replaceFirst('saved_spots(', 'saved_spots!inner('),
        )
        .eq('saved_spots.user_id', userId)
        .order('created_at', ascending: false)
        .limit(maxListedRecords);
    return rows.map((row) => Spot.fromMap(row)).toList(growable: false);
  }

  @override
  Future<List<Spot>> listLikedSpots() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return const [];

    final rows = await _client
        .from('spot_likes')
        .select('spot:spots!inner($_spotSelection)')
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(maxListedRecords);
    return rows
        .map((row) => Spot.fromMap(row['spot'] as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<List<Comment>> listComments(String spotId) async {
    final rows = await _client
        .from('comments')
        .select(_commentSelection)
        .eq('spot_id', spotId)
        .order('created_at', ascending: false)
        .limit(maxListedRecords);
    return rows.reversed
        .map((row) => Comment.fromMap(row))
        .toList(growable: false);
  }

  @override
  Future<Comment> addComment(Comment comment) async {
    return Comment.fromMap(
      await _insertOnce(
        'comments',
        comment.id,
        _requireUserId(),
        comment.toMap(),
        _commentSelection,
      ),
    );
  }

  @override
  Future<void> deleteComment(String id) async {
    final deleted = await _client
        .from('comments')
        .delete()
        .eq('id', id)
        .select('id');
    if (deleted.isEmpty) {
      throw StateError('Comment $id was not deleted.');
    }
  }

  String _requireUserId() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw StateError('Sign in to use this action.');
    return userId;
  }
}
