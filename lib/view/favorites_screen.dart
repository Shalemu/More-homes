import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/property_provider.dart';
import '../widget/property_card.dart';
import '../widget/state_views.dart';

/// Saved properties (stored on the device).
class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final favorites = context.watch<PropertyProvider>().favorites;

    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false, title: const Text('Saved')),
      body: favorites.isEmpty
          ? const EmptyView(
              icon: Icons.favorite_border_rounded,
              title: 'No saved homes yet',
              message: 'Tap the heart on any property to keep it here for later.',
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              itemCount: favorites.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, i) => PropertyTile(
                property: favorites[i],
                trailing: FavoriteButton(property: favorites[i], size: 36),
              ),
            ),
    );
  }
}
