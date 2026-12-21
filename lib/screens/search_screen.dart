import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/providers.dart';
import '../router.dart';
import 'card_tile.dart';
import 'page_body.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  String _query = '';

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Empties the box and its results, ready to type another search.
  void _clear() {
    _text.clear();
    _focus.requestFocus();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sluggr'),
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
                controller: _text,
                focusNode: _focus,
                autocorrect: false,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  labelText: 'Search cards',
                  hintText: 'Player, year, set or number',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _text.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.clear),
                          onPressed: _clear,
                        ),
                  border: const OutlineInputBorder(),
                ),
                // Searches can call eBay, so wait for the whole query.
                onSubmitted: (value) {
                  final query = value.trim();
                  // Submitting again retries, rather than showing the last
                  // result or error for the same words.
                  ref.invalidate(cardSearchProvider(query));
                  setState(() => _query = query);
                },
                // Also shows or hides the clear button.
                onChanged: (value) => setState(() {
                  if (value.trim().isEmpty) _query = '';
                }),
              ),
            ),
            Expanded(
              child: _query.isEmpty
                  ? const PageMessage(
                      'Search for a card to see its prices, as in '
                      '“trout 2011 topps update”.',
                    )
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
    final signedIn = ref.watch(currentUserProvider) != null;
    if (ref.watch(cardCatalogProvider).searchNeedsSignIn && !signedIn) {
      return PageMessage(
        'Sign in to search for cards.',
        action: FilledButton(
          onPressed: () => context.push(signInPath(from: '/')),
          child: const Text('Sign in'),
        ),
      );
    }
    return switch (ref.watch(cardSearchProvider(query))) {
      AsyncValue(value: final entries?) when entries.isEmpty => PageMessage(
        'No cards match “$query”. Try adding a year or set, as in '
        '“trout 2011 topps update”.',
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
      _ => const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Searching eBay listings…'),
          ],
        ),
      ),
    };
  }
}
