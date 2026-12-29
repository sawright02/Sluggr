import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/providers.dart';
import '../format.dart';
import '../models/card_price.dart';
import '../router.dart';
import 'app_scaffold.dart';
import 'card_image.dart';
import 'card_tile.dart';
import 'collections_screen.dart';
import 'page_body.dart';
import 'tile_grid.dart';

class CollectionScreen extends ConsumerWidget {
  const CollectionScreen({required this.collectionId, super.key});

  final String collectionId;

  Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    String current,
  ) async {
    final name = await askCollectionName(context, current: current);
    if (name == null || name == current || !context.mounted) return;
    try {
      await ref
          .read(collectionRepositoryProvider)
          .renameCollection(collectionId, name);
    } catch (_) {
      if (context.mounted) showFailure(context, 'Couldn’t rename it.');
      return;
    }
    if (context.mounted) ref.invalidate(collectionsProvider);
  }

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
    return AppScaffold(
      tab: AppTab.collections,
      appBar: AppBar(
        title: Text(value.value?.collection.name ?? 'Collection'),
        actions: [
          if (value.value case final loaded?)
            PopupMenuButton<void>(
              tooltip: 'Collection options',
              icon: const Icon(Icons.more_horiz),
              itemBuilder: (_) => [
                PopupMenuItem(
                  onTap: () => _rename(context, ref, loaded.collection.name),
                  child: const Text('Rename collection'),
                ),
                PopupMenuItem(
                  onTap: () => _delete(context, ref, loaded),
                  child: const Text('Delete collection'),
                ),
              ],
            ),
        ],
      ),
      body: PageBody(
        maxWidth: 1080,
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

/// The collection's value above its cards, laid out like a binder page.
class _Items extends StatelessWidget {
  const _Items({required this.value});

  final CollectionValue value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final items = value.items;
    return TileGrid(
      minColumns: 3,
      tileWidth: 130,
      header: Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formatCents(value.totalCents),
                style: text.displayMedium,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${cardCountLabel(value.cardCount)}, ${value.basis}.'
              '${value.askingCount > 0 ? ' Cards usually sell for less than they list for.' : ''}',
              style: text.bodySmall,
            ),
            if (value.unpricedCount > 0)
              Text(
                '${cardCountLabel(value.unpricedCount)} with no price, '
                'not counted.',
                style: text.bodySmall,
              ),
            if (value.roughCount > 0)
              Text(
                '${cardCountLabel(value.roughCount)} with a rough price, '
                'from only 1 or 2 sales or listings.',
                style: text.bodySmall,
              ),
            if (items.isEmpty) ...[
              const SizedBox(height: 28),
              const Text(
                'Nothing here yet. Search for a card, open it, and add it.',
              ),
            ],
          ],
        ),
      ),
      itemCount: items.length + 1,
      itemBuilder: (context, index, width) => index == items.length
          ? _AddTile(width: width)
          : _ItemTile(
              valued: items[index],
              width: width,
              onTap: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) => _ItemSheet(
                  collectionId: value.collection.id,
                  itemId: items[index].item.id,
                  openCard: (cardId) => context.push(cardPath(cardId)),
                ),
              ),
            ),
    );
  }
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({
    required this.valued,
    required this.width,
    required this.onTap,
  });

  final ValuedItem valued;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData(textTheme: text, colorScheme: colors) = Theme.of(context);
    final item = valued.item;
    final total = valued.totalCents;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              CardImage(
                url: valued.entry?.card.imageUrl,
                width: width,
                shadow: true,
              ),
              if (item.quantity > 1)
                Positioned(
                  right: -4,
                  top: -8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: colors.onSurface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '×${item.quantity}',
                      style: text.labelMedium?.copyWith(
                        color: colors.surface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            total == null ? 'No price' : formatCents(total),
            style: text.titleMedium,
          ),
          Text(
            valued.entry?.card.player ?? 'Unknown card',
            style: text.bodySmall?.copyWith(
              color: colors.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            [
              item.grade.label,
              if (valued.price is SoldPrice) 'sold',
              if (valued.price is AskingPrice) 'asking',
              if (valued.price?.isRough ?? false) 'rough price',
            ].join(' · '),
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// An empty binder pocket, leading to search.
class _AddTile extends StatelessWidget {
  const _AddTile({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go(searchPath()),
        child: SizedBox(
          width: width,
          height: width * 7 / 5,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add, color: colors.onSurfaceVariant),
              const SizedBox(height: 4),
              Text(
                'Add a card',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One card in the collection: its value, how many there are, and a link to
/// its prices.
class _ItemSheet extends ConsumerWidget {
  const _ItemSheet({
    required this.collectionId,
    required this.itemId,
    required this.openCard,
  });

  final String collectionId;
  final String itemId;
  final void Function(String cardId) openCard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final valued = ref
        .watch(collectionValueProvider(collectionId))
        .value
        ?.items
        .where((v) => v.item.id == itemId)
        .firstOrNull;
    if (valued == null) return const SizedBox(height: 200);

    final ThemeData(textTheme: text, colorScheme: colors) = Theme.of(context);
    final repository = ref.read(collectionRepositoryProvider);
    final ValuedItem(:item, :entry, :price) = valued;

    Future<void> change(Future<void> Function() save) async {
      try {
        await save();
      } catch (_) {
        if (context.mounted) {
          Navigator.pop(context);
          showFailure(context, 'Couldn’t save that.');
        }
        return;
      }
      if (context.mounted) ref.invalidate(collectionsProvider);
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CardImage(url: entry?.card.imageUrl, width: 84, shadow: true),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry?.card.player ?? 'Unknown card',
                        style: text.titleLarge,
                      ),
                      Text(
                        [?entry?.description, item.grade.label].join(' · '),
                        style: text.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        valued.unitCents == null
                            ? 'No price for this grade yet'
                            : '${formatCents(valued.unitCents!)} each, '
                                  '${price is SoldPrice ? 'typical sold price' : 'typical asking price'}',
                        style: text.titleMedium,
                      ),
                      if (price is SoldPrice && price.isFromOlderSales)
                        Text(
                          'No sales in the last 90 days',
                          style: text.bodySmall,
                        ),
                      if (price != null && price.isRough)
                        Text(
                          'Rough price: from only ${price.countLabel}',
                          style: text.bodySmall,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: Text('Quantity', style: text.titleMedium)),
                IconButton(
                  tooltip: item.quantity > 1 ? 'Remove one' : 'Remove card',
                  icon: Icon(
                    item.quantity > 1 ? Icons.remove : Icons.delete_outline,
                  ),
                  onPressed: () {
                    if (item.quantity > 1) {
                      change(
                        () =>
                            repository.setQuantity(item.id, item.quantity - 1),
                      );
                    } else {
                      change(() async {
                        await repository.removeItem(item.id);
                        if (context.mounted) {
                          ref.invalidate(collectionsProvider);
                          Navigator.pop(context);
                        }
                      });
                    }
                  },
                ),
                SizedBox(
                  width: 32,
                  child: Text(
                    '${item.quantity}',
                    textAlign: TextAlign.center,
                    style: text.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Add one',
                  icon: const Icon(Icons.add),
                  onPressed: () => change(
                    () => repository.setQuantity(item.id, item.quantity + 1),
                  ),
                ),
              ],
            ),
            if (entry != null) ...[
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  Navigator.pop(context);
                  openCard(entry.card.id);
                },
                child: const Text('See prices'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
