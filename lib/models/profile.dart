class Profile {
  const Profile({
    required this.id,
    required this.username,
    this.displayName,
    this.avatarUrl,
    this.bio,
    this.joinedAt,
  });

  final String id;
  final String username;
  final String? displayName;
  final String? avatarUrl;
  final String? bio;
  final DateTime? joinedAt;

  Profile withAvatar(String? url) => Profile(
    id: id,
    username: username,
    displayName: displayName,
    avatarUrl: url,
    bio: bio,
    joinedAt: joinedAt,
  );

  factory Profile.fromMap(Map<String, dynamic> map) => Profile(
    id: map['id'] as String,
    username: map['username'] as String,
    displayName: map['display_name'] as String?,
    avatarUrl: map['avatar_url'] as String?,
    bio: map['bio'] as String?,
    joinedAt: map['joined_at'] == null
        ? null
        : DateTime.parse(map['joined_at'] as String).toUtc(),
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'username': username,
    'display_name': displayName,
    'avatar_url': avatarUrl,
    'bio': bio,
    'joined_at': joinedAt?.toUtc().toIso8601String(),
  };
}
