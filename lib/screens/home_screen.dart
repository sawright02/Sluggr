import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/providers.dart';
import '../format.dart';
import '../models/card_price.dart';
import '../router.dart';
import '../theme.dart';
import 'app_scaffold.dart';
import 'brand.dart';
import 'card_image.dart';
import 'card_tile.dart';
import 'page_body.dart';
import 'price_trend.dart';
import 'pull_to_refresh.dart';

/// Where the app opens: what the user's cards are worth, or how to look up a
/// first card if they have none.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(currentUserProvider) != null;
    final cards = ref.watch(allCardsProvider);
    final start = !signedIn || (cards.value?.items.isEmpty ?? false);
    return AppScaffold(
      tab: AppTab.home,
      body: PageBody(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 12),
              child: Row(
                children: [
                  const Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Brand(),
                    ),
                  ),
                  // The start page has a search box instead.
                  if (!start)
                    IconButton(
                      tooltip: 'Search',
                      color: Theme.of(context).colorScheme.onSurface,
                      icon: const Icon(Icons.search),
                      onPressed: () => context.go(searchPath()),
                    ),
                  const AppearanceButton(),
                ],
              ),
            ),
            Expanded(
              child: !signedIn
                  ? const _Start(signedIn: false)
                  : PullToRefresh(
                      child: switch (cards) {
                        _ when start => const _Start(signedIn: true),
                        AsyncValue(value: final cards?) => _MyCards(
                          cards: cards,
                        ),
                        AsyncValue(hasError: true) => const PageMessage(
                          'Your cards aren’t loading right now. Pull down to '
                          'try again.',
                          canPull: true,
                        ),
                        _ => const Center(child: CircularProgressIndicator()),
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MyCards extends StatelessWidget {
  const _MyCards({required this.cards});

  final CardsValue cards;

  static const _shown = 5;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        _Total(cards: cards),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(child: Text('Most valuable', style: text.titleLarge)),
            TextButton(
              onPressed: () => context.go('/collections'),
              child: const Text('See all'),
            ),
          ],
        ),
        for (final (index, card) in cards.items.take(_shown).indexed) ...[
          if (index > 0) const Divider(),
          _CardRow(valued: card),
        ],
      ],
    );
  }
}

/// The value of all the user's cards, on the icon's navy in light and dark.
class _Total extends ConsumerWidget {
  const _Total({required this.cards});

  final CardsValue cards;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = sluggrTheme(Brightness.dark);
    final text = theme.textTheme;
    final history = ref.watch(valueHistoryProvider).value ?? const [];
    return Theme(
      data: theme,
      child: Material(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.go('/collections'),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('My collection', style: text.bodySmall),
                Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatCents(cards.totalCents),
                          style: text.displaySmall,
                        ),
                      ),
                    ),
                    if (history.length > 1) ...[
                      const SizedBox(width: 12),
                      PriceTrend(points: history, label: 'Your cards were'),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${cardCountLabel(cards.cardCount)}, ${cards.basis}',
                  style: text.bodySmall,
                ),
                if (cards.unpricedCount > 0)
                  Text(
                    '${cardCountLabel(cards.unpricedCount)} with no price, '
                    'not counted',
                    style: text.bodySmall,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CardRow extends StatelessWidget {
  const _CardRow({required this.valued});

  final ValuedItem valued;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ValuedItem(:item, :entry, :price, :totalCents) = valued;
    return InkWell(
      onTap: entry == null ? null : () => context.go(cardPath(item.cardId)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            CardImage(url: entry?.card.imageUrl, width: 44),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry?.card.player ?? 'Unknown card',
                    style: text.titleMedium,
                  ),
                  Text(
                    [
                      ?entry?.description,
                      item.quantity > 1
                          ? '${item.grade.label} ×${item.quantity}'
                          : item.grade.label,
                      if (price is SoldPrice) 'sold',
                      if (price is AskingPrice) 'asking',
                      if (price?.isRough ?? false) 'rough price',
                    ].join(' · '),
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              totalCents == null ? 'No price' : formatCents(totalCents),
              style: text.titleMedium,
            ),
          ],
        ),
      ),
    );
  }
}

/// For someone with no cards yet.
class _Start extends ConsumerWidget {
  const _Start({required this.signedIn});

  final bool signedIn;

  static const _examples = {
    'Griffey 1989': 'griffey 1989 upper deck',
    'Trout 2011': 'trout 2011 topps update',
    'Jeter 1993': 'jeter 1993 sp',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData(textTheme: text, colorScheme: colors) = Theme.of(context);
    final canScan = ref.watch(cardPhotoReaderProvider).isSupported;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
      children: [
        Text('What’s your card worth?', style: text.displaySmall),
        const SizedBox(height: 10),
        Text(
          canScan
              ? 'Tap Scan to take a photo of it, or look it up here.'
              : 'Look it up to see what it’s listed for on eBay.',
          style: text.bodyLarge?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        Semantics(
          button: true,
          child: Material(
            color: colors.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => context.go(searchPath()),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  spacing: 12,
                  children: [
                    Icon(Icons.search, color: colors.onSurfaceVariant),
                    Expanded(
                      child: Text(
                        'Player, year, set or number',
                        style: text.bodyLarge?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final MapEntry(key: label, value: query) in _examples.entries)
              ActionChip(
                label: Text(label),
                labelStyle: text.labelLarge?.copyWith(color: colors.primary),
                backgroundColor: colors.surfaceContainerHighest,
                side: BorderSide.none,
                shape: const StadiumBorder(),
                onPressed: () => context.go(searchPath(query)),
              ),
          ],
        ),
        if (!signedIn) ...[
          const SizedBox(height: 28),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              onPressed: () => context.push(signInPath(from: '/')),
              child: const Text('Sign in to see your cards'),
            ),
          ),
        ],
      ],
    );
  }
}
