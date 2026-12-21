import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/providers.dart';
import '../format.dart';
import 'card_image.dart';
import 'card_tile.dart';
import 'collections_screen.dart';
import 'page_body.dart';

class CollectionScreen extends ConsumerWidget {
  const CollectionScreen({required this.collectionId, super.key});

  final String collectionId;

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    CollectionValue value,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${value.collection.name}?'),
        content: Text(
          value.items.isEmpty
              ? 'This can’t be undone.'
              : 'This removes it and the ${cardCountLabel(value.cardCount)} '
                    'in it. This can’t be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final repository = ref.read(collectionRepositoryProvider);
    try {
      await repository.deleteCollection(collectionId);
    } catch (_) {
      if (context.mounted) showFailure(context, 'Couldn’t delete it.');
      return;
    }
    if (context.mounted) context.go('/collections');
    ref.invalidate(collectionsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(collectionValueProvider(collectionId));
    return Scaffold(
      appBar: AppBar(
        title: Text(value.value?.collection.name ?? 'Collection'),
        actions: [
          if (value.value case final loaded?)
            IconButton(
              tooltip: 'Delete collection',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _delete(context, ref, loaded),
            ),
        ],
      ),
      body: PageBody(
        child: switch (value) {
          AsyncData(value: null) => const PageMessage(
            'This collection doesn’t exist.',
          ),
          AsyncValue(value: final value?) => _Items(value: value),
          AsyncValue(hasError: true) => const PageMessage(
            'This collection isn’t loading right now. Try again shortly.',
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }
}

class _Items extends ConsumerWidget {
  const _Items({required this.value});

  final CollectionValue value;

  Future<void> _change(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function() change,
  ) async {
    try {
      await change();
    } catch (_) {
      if (context.mounted) showFailure(context, 'Couldn’t save that.');
    }
    ref.invalidate(collectionsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final repository = ref.read(collectionRepositoryProvider);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Estimated value', style: text.labelLarge),
        Text(formatCents(value.totalCents), style: text.displaySmall),
        Text(cardCountLabel(value.cardCount)),
        if (value.unpricedCount > 0)
          Text(
            '${cardCountLabel(value.unpricedCount)} with no price, '
            'not counted.',
          ),
        if (value.roughCount > 0)
          Text(
            '${cardCountLabel(value.roughCount)} with a rough price, '
            'from only 1 or 2 listings.',
          ),
        const SizedBox(height: 8),
        Text(
          'Each card is valued at its typical eBay asking price for its grade. '
          'Cards usually sell for less.',
          style: text.bodySmall,
        ),
        const SizedBox(height: 16),
        if (value.items.isEmpty)
          const PageMessage(
            'Nothing here yet. Open a card and tap Add to collection.',
          ),
        for (final valued in value.items)
          _ItemTile(
            valued: valued,
            onAdd: () => _change(
              context,
              ref,
              () => repository.setQuantity(
                valued.item.id,
                valued.item.quantity + 1,
              ),
            ),
            onRemove: () => _change(
              context,
              ref,
              () => valued.item.quantity > 1
                  ? repository.setQuantity(
                      valued.item.id,
                      valued.item.quantity - 1,
                    )
                  : repository.removeItem(valued.item.id),
            ),
          ),
      ],
    );
  }
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({
    required this.valued,
    required this.onAdd,
    required this.onRemove,
  });

  final ValuedItem valued;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final entry = valued.entry;
    final item = valued.item;
    final total = valued.totalCents;
    return Card.outlined(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          ListTile(
            leading: CardImage(url: entry?.card.imageUrl, width: 40),
            title: Text(entry?.card.player ?? 'Unknown card'),
            subtitle: Text([?entry?.description, item.grade.label].join(' · ')),
            trailing: Text(
              total == null ? 'No price' : formatCents(total),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            onTap: entry == null
                ? null
                : () => context.push(cardPath(entry.card.id)),
          ),
          if (valued.price case final price? when price.isRough)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, size: 16),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Rough price: from only ${price.listings} eBay '
                      '${price.listings == 1 ? 'listing' : 'listings'}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(left: 16, right: 4, bottom: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    valued.unitCents == null
                        ? 'Quantity ${item.quantity}'
                        : 'Quantity ${item.quantity} × '
                              '${formatCents(valued.unitCents!)}',
                  ),
                ),
                IconButton(
                  tooltip: item.quantity > 1 ? 'Remove one' : 'Remove card',
                  icon: Icon(
                    item.quantity > 1 ? Icons.remove : Icons.delete_outline,
                  ),
                  onPressed: onRemove,
                ),
                IconButton(
                  tooltip: 'Add one',
                  icon: const Icon(Icons.add),
                  onPressed: onAdd,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
