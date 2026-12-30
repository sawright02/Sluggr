import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/providers.dart';
import '../format.dart';
import '../router.dart';
import 'app_scaffold.dart';
import 'card_image.dart';
import 'page_body.dart';

class CollectionsScreen extends ConsumerWidget {
  const CollectionsScreen({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final name = await askCollectionName(context);
    if (name == null) return;
    try {
      await ref.read(collectionRepositoryProvider).createCollection(name);
    } catch (_) {
      if (context.mounted) showFailure(context, 'Couldn’t create it.');
    }
    ref.invalidate(collectionsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    return AppScaffold(
      tab: AppTab.collections,
      appBar: PageTitleBar(
        'My collections',
        actions: [
          PopupMenuButton<void>(
            tooltip: 'Account',
            icon: const Icon(Icons.account_circle),
            itemBuilder: (context) => [
              PopupMenuItem(enabled: false, child: Text(user?.email ?? '')),
              PopupMenuItem(
                onTap: () {
                  final auth = ref.read(authServiceProvider);
                  // Leave first, or the router sends a signed-out user here
                  // to the sign-in page.
                  context.go('/');
                  auth.signOut();
                },
                child: const Text('Sign out'),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('New collection'),
      ),
      body: PageBody(
        child: switch (ref.watch(collectionsProvider)) {
          AsyncValue(value: final all?) when all.isEmpty => const PageMessage(
            'No collections yet. Open a card and tap Add to collection, '
            'or create one here.',
          ),
          AsyncValue(value: final all?) => ListView(
            padding: const EdgeInsets.only(bottom: 88),
            children: [
              for (final contents in all)
                _CollectionTile(
                  id: contents.collection.id,
                  name: contents.collection.name,
                ),
            ],
          ),
          AsyncValue(hasError: true) => const PageMessage(
            'Your collections aren’t loading right now. Try again shortly.',
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }
}

class _CollectionTile extends ConsumerWidget {
  const _CollectionTile({required this.id, required this.name});

  final String id;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(collectionValueProvider(id)).value;
    final text = Theme.of(context).textTheme;
    final covers = [
      for (final item in value?.items ?? const <ValuedItem>[])
        ?item.entry?.card.imageUrl,
    ].take(3).toList();
    return InkWell(
      onTap: () => context.go(collectionPath(id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          children: [
            _Covers(urls: covers),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: text.titleMedium),
                  if (value != null)
                    Text(
                      cardCountLabel(value.cardCount),
                      style: text.bodySmall,
                    ),
                ],
              ),
            ),
            if (value != null) ...[
              const SizedBox(width: 12),
              Text(formatCents(value.totalCents), style: text.titleMedium),
            ],
          ],
        ),
      ),
    );
  }
}

/// Up to three of a collection's cards, overlapping like a held hand.
class _Covers extends StatelessWidget {
  const _Covers({required this.urls});

  final List<String> urls;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 84,
      height: 68,
      child: Stack(
        children: [
          if (urls.isEmpty) const CardImage(url: null, width: 48),
          for (final (index, url) in urls.indexed.toList().reversed)
            Positioned(
              left: index * 18,
              child: CardImage(url: url, width: 48, shadow: true),
            ),
        ],
      ),
    );
  }
}

/// Asks for a new collection's name, or a new name for the one called
/// [current]. Null if cancelled.
Future<String?> askCollectionName(BuildContext context, {String? current}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _NameDialog(current: current),
  );
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({this.current});

  final String? current;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController.fromValue(
    // Selected, so typing replaces the old name.
    TextEditingValue(
      text: widget.current ?? '',
      selection: TextSelection(
        baseOffset: 0,
        extentOffset: widget.current?.length ?? 0,
      ),
    ),
  );
  final _focus = FocusNode();

  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _clear() {
    _name.clear();
    _focus.requestFocus();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isNotEmpty) Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) {
    final renaming = widget.current != null;
    return AlertDialog(
      title: Text(renaming ? 'Rename collection' : 'New collection'),
      content: ListenableBuilder(
        listenable: _name,
        builder: (context, _) => TextField(
          controller: _name,
          focusNode: _focus,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Name',
            suffixIcon: _name.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear name',
                    icon: const Icon(Icons.clear),
                    onPressed: _clear,
                  ),
          ),
          onSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ListenableBuilder(
          listenable: _name,
          builder: (context, _) => FilledButton(
            onPressed: _name.text.trim().isEmpty ? null : _save,
            child: Text(renaming ? 'Save' : 'Create'),
          ),
        ),
      ],
    );
  }
}

void showFailure(BuildContext context, String what) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('$what Check your connection and try again.')),
  );
}
