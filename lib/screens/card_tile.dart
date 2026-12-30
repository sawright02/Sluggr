import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/card_catalog.dart';
import '../data/providers.dart';
import '../format.dart';
import '../models/card_price.dart';
import '../theme.dart';
import 'card_image.dart';

String cardPath(String cardId) => '/cards/${Uri.encodeComponent(cardId)}';

/// A card found by searching or scanning, with its last saved price, or one
/// looked up now if it has none.
class CardTile extends ConsumerWidget {
  const CardTile({
    required this.entry,
    required this.width,
    required this.onTap,
    super.key,
  });

  final CatalogEntry entry;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final price = ref.watch(savedPriceProvider(entry.card.id));
    final missing = price.hasValue && price.value == null;
    final checking =
        missing &&
        (ref.watch(priceLookupProvider(entry.card.id)).isLoading ||
            price.isLoading);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: width,
            padding: const EdgeInsets.symmetric(vertical: 18),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: cardTint(context, entry.card.id),
              borderRadius: BorderRadius.circular(18),
            ),
            child: CardImage(
              url: entry.card.imageUrl,
              width: width * 0.68,
              shadow: true,
            ),
          ),
          const SizedBox(height: 10),
          // Blank until the price loads, and if it can't.
          switch (price) {
            AsyncValue(value: final price?) => _Price(price: price),
            AsyncValue(hasValue: true) => Text(
              checking ? 'Checking price…' : 'No price yet',
              style: text.bodySmall,
            ),
            _ => Text('', style: text.titleMedium),
          },
          Text(
            entry.card.player,
            style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          Text(entry.description, style: text.bodySmall),
        ],
      ),
    );
  }
}

class _Price extends StatelessWidget {
  const _Price({required this.price});

  final CardPrice price;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Wrap(
      spacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(formatCents(price.priceCents), style: text.titleMedium),
        Text(
          [
            price.grade.label,
            price is SoldPrice ? 'sold' : 'asking',
            if (price.isRough) 'rough price',
          ].join(' · '),
          style: text.bodySmall,
        ),
      ],
    );
  }
}
