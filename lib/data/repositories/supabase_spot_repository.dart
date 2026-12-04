import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/comment.dart';
import '../../models/spot.dart';
import 'spot_repository.dart';

class SupabaseSpotRepository implements SpotRepository {
  SupabaseSpotRepository(this._client);

  final SupabaseClient _client;

  static const _spotSelection =
      '*, author:profiles!spots_author_id_fkey(*), likes:spot_likes(count)';
  static const _commentSelection =
      '*, author:profiles!comments_author_id_fkey(*)';

  @override
  Future<List<Spot>> listSpots() async {
    final rows = await _client
        .from('spots')
        .select(_spotSelection)
        .order('created_at', ascending: false);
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
  Future<Spot> createSpot(Spot spot) async {
    final row = await _client
        .from('spots')
        .insert(spot.toMap())
        .select(_spotSelection)
        .single();
    return Spot.fromMap(row);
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
    await _client.from('spots').delete().eq('id', id);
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

    final savedRows = await _client
        .from('saved_spots')
        .select('spot_id')
        .eq('user_id', userId);
    final ids = savedRows.map((row) => row['spot_id'] as String).toList();
    if (ids.isEmpty) return const [];

    final rows = await _client
        .from('spots')
        .select(_spotSelection)
        .inFilter('id', ids);
    final spots = rows.map((row) => Spot.fromMap(row)).toList();
    spots.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(spots);
  }

  @override
  Future<List<Comment>> listComments(String spotId) async {
    final rows = await _client
        .from('comments')
        .select(_commentSelection)
        .eq('spot_id', spotId)
        .order('created_at');
    return rows.map((row) => Comment.fromMap(row)).toList(growable: false);
  }

  @override
  Future<Comment> addComment(Comment comment) async {
    final row = await _client
        .from('comments')
        .insert(comment.toMap())
        .select(_commentSelection)
        .single();
    return Comment.fromMap(row);
  }

  String _requireUserId() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw StateError('Sign in to use this action.');
    return userId;
  }
}
