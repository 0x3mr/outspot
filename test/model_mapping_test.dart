import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/models/comment.dart';
import 'package:outspot/models/profile.dart';
import 'package:outspot/models/spot.dart';

void main() {
  group('Profile row mapping', () {
    test('maps database names and keeps optional fields nullable', () {
      final profile = Profile.fromMap({
        'id': 'profile-id',
        'username': 'maya_h',
        'display_name': 'Maya',
        'avatar_url': null,
        'bio': null,
        'joined_at': null,
      });

      expect(profile.id, 'profile-id');
      expect(profile.displayName, 'Maya');
      expect(profile.avatarUrl, isNull);
      expect(profile.bio, isNull);
      expect(profile.joinedAt, isNull);
    });
  });

  group('Spot row mapping', () {
    test('maps optional fields, tags, dates, and embedded like counts', () {
      final spot = Spot.fromMap({
        'id': 'spot-id',
        'author': {
          'id': 'profile-id',
          'username': 'maya_h',
          'display_name': 'Maya',
          'avatar_url': null,
          'bio': null,
          'joined_at': null,
        },
        'caption': 'A quiet cafe',
        'created_at': '2026-10-01T12:00:00Z',
        'place_name': null,
        'latitude': null,
        'longitude': null,
        'photo_reference': null,
        'tags': ['cafe', 'quiet'],
        'budget_label': null,
        'likes': [
          {'count': 7},
        ],
      });

      expect(spot.author.username, 'maya_h');
      expect(spot.placeName, isNull);
      expect(spot.latitude, isNull);
      expect(spot.tags, ['cafe', 'quiet']);
      expect(spot.likeCount, 7);
      expect(spot.createdAt, DateTime.utc(2026, 10, 1, 12));
    });

    test('rejects malformed required timestamps as a parse error', () {
      expect(
        () => Spot.fromMap({
          'id': 'spot-id',
          'author': {'id': 'profile-id', 'username': 'maya_h'},
          'caption': 'A spot',
          'created_at': 'not-a-time',
        }),
        throwsFormatException,
      );
    });
  });

  test('maps comment authors and timestamps', () {
    final comment = Comment.fromMap({
      'id': 'comment-id',
      'spot_id': 'spot-id',
      'author': {'id': 'profile-id', 'username': 'maya_h'},
      'text': 'Adding this to my list!',
      'created_at': '2026-10-01T12:00:00Z',
    });

    expect(comment.author.id, 'profile-id');
    expect(comment.createdAt, DateTime.utc(2026, 10, 1, 12));
  });
}
