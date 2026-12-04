import 'profile.dart';

class Comment {
  const Comment({
    required this.id,
    required this.spotId,
    required this.author,
    required this.text,
    required this.createdAt,
  });

  final String id;
  final String spotId;
  final Profile author;
  final String text;
  final DateTime createdAt;

  factory Comment.fromMap(Map<String, dynamic> map) => Comment(
    id: map['id'] as String,
    spotId: map['spot_id'] as String,
    author: Profile.fromMap(Map<String, dynamic>.from(map['author'] as Map)),
    text: map['text'] as String,
    createdAt: DateTime.parse(map['created_at'] as String).toUtc(),
  );

  Map<String, dynamic> toMap({bool includeIdentity = false}) => {
    if (includeIdentity) 'id': id,
    if (includeIdentity) 'created_at': createdAt.toUtc().toIso8601String(),
    'spot_id': spotId,
    'author_id': author.id,
    'text': text,
  };
}
