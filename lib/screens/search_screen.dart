import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/providers.dart';
import 'card_tile.dart';
import 'page_body.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Card Price App'),
        actions: [
          IconButton(
            tooltip: 'My collections',
            icon: const Icon(Icons.collections_bookmark_outlined),
            onPressed: () => context.go('/collections'),
          ),
        ],
      ),
      floatingActionButton: ref.watch(cardPhotoReaderProvider).isSupported
          ? FloatingActionButton.extended(
              onPressed: () => context.go('/scan'),
              icon: const Icon(Icons.photo_camera),
              label: const Text('Scan card'),
            )
          : null,
      body: PageBody(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                autocorrect: false,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  labelText: 'Search cards',
                  hintText: 'Player, year, set or number',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
                onChanged: (value) => setState(() => _query = value.trim()),
              ),
            ),
            Expanded(
              child: _query.isEmpty
                  ? const PageMessage('Search for a card to see its prices.')
                  : _Results(query: _query),
            ),
          ],
        ),
      ),
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results({required this.query});

  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(cardSearchProvider(query))) {
      AsyncValue(value: final entries?) when entries.isEmpty => PageMessage(
        'No cards match “$query”.',
      ),
      AsyncValue(value: final entries?) => ListView.builder(
        // Keeps the last result clear of the scan button.
        padding: const EdgeInsets.only(bottom: 88),
        itemCount: entries.length,
        itemBuilder: (context, index) {
          final entry = entries[index];
          return CardTile(
            entry: entry,
            onTap: () => context.go(cardPath(entry.card.id)),
          );
        },
      ),
      AsyncValue(hasError: true) => const PageMessage(
        'Search isn’t working right now. Try again shortly.',
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}
