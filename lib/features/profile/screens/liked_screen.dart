import 'package:flutter/material.dart';

import '../../shared/spot_collection_list.dart';

class LikedScreen extends StatelessWidget {
  const LikedScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Liked spots')),
    body: SpotCollectionList(
      name: 'liked',
      load: (repository) => repository.listLikedSpots(),
      // Cards also show the saved state.
      revision: (provider) => provider.postsRevision + provider.savedRevision,
      emptyTitle: 'No liked spots yet',
      emptyMessage: 'Tap the heart on any spot to find it here again.',
      emptyIcon: Icons.favorite_border_rounded,
    ),
  );
}
