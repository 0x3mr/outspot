import '../../models/comment.dart';
import '../../models/profile.dart';
import '../../models/spot.dart';

final sampleProfile = Profile(
  id: 'profile-1',
  username: 'outspot_user',
  displayName: 'Outspot Explorer',
  bio: 'Collecting quiet cafes, rooftop views, and gardens around Cairo.',
  joinedAt: DateTime.utc(2025, 12, 14),
);

final sampleProfiles = <Profile>[
  sampleProfile,
  Profile(
    id: 'profile-2',
    username: 'noor_in_cairo',
    displayName: 'Noor Hassan',
    bio: 'Bookshops, breakfast, and little corners of the city.',
    joinedAt: DateTime.utc(2025, 11, 8),
  ),
  Profile(
    id: 'profile-3',
    username: 'karim.outdoors',
    displayName: 'Karim Adel',
    bio: 'Finding green spaces and good coffee around Cairo.',
    joinedAt: DateTime.utc(2025, 10, 21),
  ),
];

final sampleSpots = <Spot>[
  Spot(
    id: 'spot-1',
    author: sampleProfile,
    caption: 'A great place to discover and share.',
    placeName: 'Sample Cafe',
    latitude: 30.0444,
    longitude: 31.2357,
    tags: ['good_for_studying', 'affordable'],
    budgetLabel: 'under_100_egp',
    likeCount: 24,
    createdAt: DateTime.utc(2026, 1, 3),
  ),
  Spot(
    id: 'spot-2',
    author: sampleProfile,
    caption: 'A quiet spot for your next outing.',
    placeName: 'Sample Garden',
    latitude: 30.0131,
    longitude: 31.2089,
    tags: ['outdoor', 'peaceful'],
    budgetLabel: 'free',
    likeCount: 42,
    createdAt: DateTime.utc(2026, 1, 2),
  ),
  Spot(
    id: 'spot-3',
    author: sampleProfile,
    caption:
        'An incredible rooftop viewpoint overlooking the city skyline with soft ambient lighting, cozy lounge pods, specialty drinks, and panoramic sunset views that stretch across the entire bay.',
    placeName: 'Neon Horizon Rooftop',
    latitude: 30.0500,
    longitude: 31.2400,
    tags: ['outdoor'],
    budgetLabel: '300_plus_egp',
    likeCount: 128,
    createdAt: DateTime.utc(2026, 1, 1),
  ),
  Spot(
    id: 'spot-4',
    author: sampleProfiles[1],
    caption: 'Slow mornings, warm bread, and a table by the window.',
    placeName: 'Zamalek Bakery',
    latitude: 30.0615,
    longitude: 31.2197,
    tags: ['affordable'],
    budgetLabel: '100_300_egp',
    likeCount: 36,
    createdAt: DateTime.utc(2025, 12, 30),
  ),
  Spot(
    id: 'spot-5',
    author: sampleProfiles[2],
    caption: 'A leafy path that makes the city feel far away for a while.',
    placeName: 'Al-Azhar Park',
    latitude: 30.0408,
    longitude: 31.2644,
    tags: ['outdoor', 'peaceful'],
    budgetLabel: 'under_100_egp',
    likeCount: 57,
    createdAt: DateTime.utc(2025, 12, 28),
  ),
  Spot(
    id: 'spot-6',
    author: sampleProfiles[1],
    caption:
        'A calm corner for browsing, reading, and escaping the afternoon heat.',
    placeName: 'Townhouse Bookshop',
    latitude: 30.0561,
    longitude: 31.2394,
    tags: ['quiet', 'good_for_studying'],
    budgetLabel: 'free',
    likeCount: 19,
    createdAt: DateTime.utc(2025, 12, 25),
  ),
];

const sampleSavedSpotIds = {'spot-2', 'spot-3', 'spot-5'};

final sampleComments = <Comment>[
  Comment(
    id: 'comment-1',
    spotId: 'spot-1',
    author: sampleProfile,
    text: 'Adding this to my list!',
    createdAt: DateTime.utc(2026, 1, 3),
  ),
  Comment(
    id: 'comment-2',
    spotId: 'spot-3',
    author: sampleProfiles[1],
    text: 'The sunset from here is beautiful.',
    createdAt: DateTime.utc(2026, 1, 2),
  ),
  Comment(
    id: 'comment-3',
    spotId: 'spot-5',
    author: sampleProfiles[2],
    text: 'Go near golden hour for the best light.',
    createdAt: DateTime.utc(2025, 12, 29),
  ),
  Comment(
    id: 'comment-4',
    spotId: 'spot-4',
    author: sampleProfile,
    text: 'Adding this to my weekend list!',
    createdAt: DateTime.utc(2025, 12, 31),
  ),
];
