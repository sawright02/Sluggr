import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/card_catalog.dart';
import '../data/providers.dart';
import '../data/recent_searches.dart';
import '../format.dart';
import '../router.dart';
import 'app_scaffold.dart';
import 'card_tile.dart';
import 'page_body.dart';
import 'tile_grid.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({this.query, super.key});

  /// Searched for right away, if given.
  final String? query;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final _text = TextEditingController(text: _query);
  final _focus = FocusNode();
  late String _query = widget.query?.trim() ?? '';

  @override
  void initState() {
    super.initState();
    if (_query.isEmpty) return;
    // Providers can't change while the page is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(recentSearchesProvider.notifier).add(_query);
    });
  }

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

  void _search(String value) {
    final query = value.trim();
    // Searching again retries, rather than showing the last result or error
    // for the same words.
    ref.invalidate(cardSearchProvider(query));
    ref.read(recentSearchesProvider.notifier).add(query);
    setState(() => _query = query);
  }

  /// Searches for [query] again.
  void _repeat(String query) {
    _text.text = query;
    _focus.unfocus();
    _search(query);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      tab: AppTab.home,
      body: PageBody(
        maxWidth: 1080,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 20, 16),
              child: Row(
                spacing: 4,
                children: [
                  const BackButton(),
                  Expanded(
                    child: TextField(
                      controller: _text,
                      focusNode: _focus,
                      autofocus: _query.isEmpty,
                      autocorrect: false,
                      textInputAction: TextInputAction.search,
                      // Phones leave the keyboard up otherwise, over the tab
                      // bar. A scroll starts with a touch, so it counts too.
                      onTapOutside: (_) => _focus.unfocus(),
                      decoration: InputDecoration(
                        hintText: 'Player, year, set or number',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _text.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear search',
                                icon: const Icon(Icons.clear),
                                onPressed: _clear,
                              ),
                      ),
                      // Searches can call eBay, so wait for the whole query.
                      onSubmitted: _search,
                      // Also shows or hides the clear button.
                      onChanged: (value) => setState(() {
                        if (value.trim().isEmpty) _query = '';
                      }),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _query.isEmpty
                  ? _RecentSearches(onSearch: _repeat)
                  : _Results(query: _query),
            ),
          ],
        ),
      ),
    );
  }
}

/// Earlier searches to repeat or delete, or a hint if there are none.
class _RecentSearches extends ConsumerWidget {
  const _RecentSearches({required this.onSearch});

  final ValueChanged<String> onSearch;

  Future<void> _clearAll(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear all recent searches?'),
        content: const Text('This can’t be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear all'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      ref.read(recentSearchesProvider.notifier).clear();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final searches = ref.watch(recentSearchesProvider);
    if (searches.isEmpty) {
      return const PageMessage(
        'Search for a card to see its prices, as in '
        '“trout 2011 topps update”.',
      );
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 20, right: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Recent searches',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton(
                onPressed: () => _clearAll(context, ref),
                child: const Text('Clear all'),
              ),
            ],
          ),
        ),
        for (final query in searches)
          ListTile(
            key: ValueKey(query),
            contentPadding: const EdgeInsets.only(left: 20, right: 12),
            leading: const Icon(Icons.history),
            title: Text(query, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: IconButton(
              tooltip: 'Remove “$query”',
              icon: const Icon(Icons.clear),
              onPressed: () =>
                  ref.read(recentSearchesProvider.notifier).remove(query),
            ),
            onTap: () => onSearch(query),
          ),
      ],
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
          onPressed: () => context.push(signInPath(from: searchPath(query))),
          child: const Text('Sign in'),
        ),
      );
    }
    return switch (ref.watch(cardSearchProvider(query))) {
      AsyncValue(value: SearchResults(cards: [])) => PageMessage(
        'No cards match “$query”. Try adding a year or set, as in '
        '“trout 2011 topps update”.',
      ),
      AsyncValue(value: SearchResults(cards: final entries, :final close)) =>
        TileGrid(
          header: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(
              close
                  ? 'No exact match for “$query”. These come close.'
                  : '${cardCountLabel(entries.length)} for “$query”',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          itemCount: entries.length,
          itemBuilder: (context, index, width) => CardTile(
            entry: entries[index],
            width: width,
            onTap: () => context.go(foundCardPath(entries[index].card.id)),
          ),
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
