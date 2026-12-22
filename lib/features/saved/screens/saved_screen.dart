import 'package:flutter/material.dart';

import '../../shared/spot_collection_list.dart';

class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context) => SpotCollectionList(
    name: 'saved',
    load: (repository) => repository.listSavedSpots(),
    revision: (provider) => provider.savedRevision,
    emptyTitle: 'Your saved spots live here',
    emptyMessage:
        'Tap Save on any spot to keep it here. Saved spots are '
        'only visible to you.',
    emptyIcon: Icons.bookmark_border,
  );
}
