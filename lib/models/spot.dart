import 'profile.dart';

class Spot {
  const Spot({
    required this.id,
    required this.author,
    required this.caption,
    required this.createdAt,
    this.placeName,
    this.latitude,
    this.longitude,
    this.photoReference,
    this.tags = const [],
    this.budgetLabel,
    this.likeCount = 0,
    this.isSaved = false,
  });

  final String id;
  final Profile author;
  final String caption;
  final DateTime createdAt;
  final String? placeName;
  final double? latitude;
  final double? longitude;
  final String? photoReference;
  final List<String> tags;
  final String? budgetLabel;
  final int? likeCount;
  final bool isSaved;

  Spot withSaved(bool saved) => saved == isSaved
      ? this
      : Spot(
          id: id,
          author: author,
          caption: caption,
          createdAt: createdAt,
          placeName: placeName,
          latitude: latitude,
          longitude: longitude,
          photoReference: photoReference,
          tags: tags,
          budgetLabel: budgetLabel,
          likeCount: likeCount,
          isSaved: saved,
        );

  factory Spot.fromMap(Map<String, dynamic> map) => Spot(
    id: map['id'] as String,
    author: Profile.fromMap(Map<String, dynamic>.from(map['author'] as Map)),
    caption: map['caption'] as String,
    createdAt: DateTime.parse(map['created_at'] as String).toUtc(),
    placeName: map['place_name'] as String?,
    latitude: (map['latitude'] as num?)?.toDouble(),
    longitude: (map['longitude'] as num?)?.toDouble(),
    photoReference: map['photo_reference'] as String?,
    tags: List<String>.from(map['tags'] as List? ?? const []),
    budgetLabel: map['budget_label'] as String?,
    isSaved: (map['saved_spots'] as List?)?.isNotEmpty ?? false,
    likeCount: map['like_count'] as int? ?? _embeddedCount(map['likes']) ?? 0,
  );

  Map<String, dynamic> toMap({bool includeIdentity = false}) => {
    if (includeIdentity) 'id': id,
    if (includeIdentity) 'created_at': createdAt.toUtc().toIso8601String(),
    'author_id': author.id,
    'caption': caption,
    'place_name': placeName,
    'latitude': latitude,
    'longitude': longitude,
    'photo_reference': photoReference,
    'tags': tags,
    'budget_label': budgetLabel,
  };
}

int? _embeddedCount(dynamic value) {
  if (value is! List || value.isEmpty || value.first is! Map) return null;
  final count = (value.first as Map)['count'];
  return count is num ? count.toInt() : null;
}
