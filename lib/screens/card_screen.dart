import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/card_catalog.dart';
import '../data/providers.dart';
import '../format.dart';
import '../models/card_price.dart';
import '../models/grade.dart';
import '../router.dart';
import '../theme.dart';
import 'add_to_collection_sheet.dart';
import 'card_image.dart';
import 'card_tile.dart';
import 'page_body.dart';
import 'price_trend.dart';

class CardScreen extends ConsumerWidget {
  const CardScreen({required this.cardId, super.key});

  final String cardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = ref.watch(cardProvider(cardId));
    final prices = ref.watch(cardPricesProvider(cardId));
    if ((entry, prices) case (
      AsyncValue(value: final entry?),
      AsyncValue(value: final prices?),
    )) {
      return _CardPrices(entry: entry, prices: prices);
    }
    return Scaffold(
      appBar: AppBar(),
      body: PageBody(
        child: switch ((entry, prices)) {
          (AsyncData(value: null), _) => const PageMessage(
            'This card isn’t in the catalog.',
          ),
          (AsyncValue(hasError: true), _) ||
          (_, AsyncValue(hasError: true)) => const PageMessage(
            'Prices aren’t loading right now. Try again shortly.',
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }
}

class _CardPrices extends ConsumerStatefulWidget {
  const _CardPrices({required this.entry, required this.prices});

  final CatalogEntry entry;
  final CardPrices prices;

  @override
  ConsumerState<_CardPrices> createState() => _CardPricesState();
}

class _CardPricesState extends ConsumerState<_CardPrices> {
  Grade? _picked;

  @override
  Widget build(BuildContext context) {
    final ThemeData(textTheme: text, colorScheme: colors) = Theme.of(context);
    final CardPrices(:listings, :asking, :sold, :listingsStatus) =
        widget.prices;
    final grades = {
      for (final price in sold) price.grade,
      for (final price in asking) price.grade,
      for (final listing in listings) listing.grade,
    }.toList()..sort(_compareGrades);
    final grade = grades.contains(_picked) ? _picked : grades.firstOrNull;
    final gradeListings = listings.where((l) => l.grade == grade).toList()
      ..sort((a, b) => a.priceCents.compareTo(b.priceCents));
    final gradeAsking = asking.where((p) => p.grade == grade).toList();
    final gradeSold = sold.where((p) => p.grade == grade).toList();
    final latestSold = gradeSold.firstOrNull;
    final latestAsking = gradeAsking.firstOrNull;

    final details = [
      Text(widget.entry.card.player, style: text.headlineMedium),
      const SizedBox(height: 2),
      Text(
        widget.entry.description,
        style: text.bodyLarge?.copyWith(color: colors.onSurfaceVariant),
      ),
      if (widget.entry.card.imageUrl != null)
        Text('Photo from an eBay listing', style: text.bodySmall),
      const SizedBox(height: 18),
      if (grade == null) ...[
        const PageMessage('No prices for this card yet.'),
        if (listingsStatus != ListingsStatus.loaded)
          _ListingsProblem(
            status: listingsStatus,
            cardId: widget.entry.card.id,
          ),
      ] else ...[
        _GradePicker(
          grades: grades,
          picked: grade,
          onPicked: (picked) => setState(() => _picked = picked),
        ),
        const SizedBox(height: 20),
        if (latestSold != null) ...[
          _TypicalPrice(
            title: 'Typical sold price',
            prices: gradeSold,
            trendLabel: 'Sold price was',
            note:
                '${_basis(latestSold)} since ${formatDate(latestSold.since)}, '
                'on eBay and other marketplaces.'
                '${latestSold.isFromOlderSales ? ' None in the last 90 days, so this price may be out of date.' : ''}',
          ),
          if (latestAsking != null) ...[
            const SizedBox(height: 12),
            Text(
              'Typical asking price: ${formatCents(latestAsking.priceCents)}, '
              'from ${latestAsking.countLabel}',
              style: text.bodyMedium,
            ),
          ],
          const SizedBox(height: 28),
        ] else if (latestAsking != null) ...[
          _TypicalPrice(
            title: 'Typical asking price',
            prices: gradeAsking,
            trendLabel: 'Asking price was',
            note:
                '${_basis(latestAsking)} · ${formatDate(latestAsking.date)}. '
                'Cards usually sell for less than they list for.',
          ),
          const SizedBox(height: 28),
        ],
        Text('For sale now', style: text.titleLarge),
        const SizedBox(height: 4),
        if (listingsStatus != ListingsStatus.loaded)
          _ListingsProblem(status: listingsStatus, cardId: widget.entry.card.id)
        else ...[
          Text(
            'Buy It Now listings on eBay. Prices don’t include shipping.',
            style: text.bodySmall,
          ),
          const SizedBox(height: 8),
          if (gradeListings.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text('No ${grade.label} copies for sale.'),
            ),
          for (final listing in gradeListings)
            _PriceRow(
              label: listing.title,
              cents: listing.priceCents,
              url: listing.url,
            ),
        ],
        const SizedBox(height: 28),
        if (gradeSold.isNotEmpty) ...[
          Text('Sold price history', style: text.titleLarge),
          const SizedBox(height: 4),
          Text(
            'The typical sold price, worked out each day from sales in the '
            'last 90 days, or 180 if there were none.',
            style: text.bodySmall,
          ),
          const SizedBox(height: 8),
          for (final price in gradeSold)
            _PriceRow(label: formatDate(price.date), cents: price.priceCents),
          const SizedBox(height: 28),
        ],
        Text('Asking price history', style: text.titleLarge),
        const SizedBox(height: 4),
        Text(
          'The typical asking price on each day this card was looked up.',
          style: text.bodySmall,
        ),
        const SizedBox(height: 8),
        if (gradeAsking.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text('No ${grade.label} prices saved yet.'),
          ),
        for (final price in gradeAsking)
          _PriceRow(label: formatDate(price.date), cents: price.priceCents),
      ],
    ];

    Widget photo({required double maxHeight}) => CardPhoto(
      url: widget.entry.card.imageUrl,
      maxWidth: maxHeight,
      maxHeight: maxHeight,
    );
    final tint = cardTint(context, widget.entry.card.id);
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      bottomNavigationBar: _AddBar(
        label: grade == null
            ? 'Add to collection'
            : 'Add ${grade.label} to collection',
        onPressed: () => addToCollection(
          context,
          ref,
          cardId: widget.entry.card.id,
          grade: grade,
        ),
      ),
      body: Stack(
        children: [
          LayoutBuilder(
            builder: (context, constraints) => constraints.maxWidth < 900
                ? ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      Container(
                        color: tint,
                        padding: EdgeInsets.fromLTRB(24, top + 20, 24, 24),
                        alignment: Alignment.center,
                        child: photo(maxHeight: 280),
                      ),
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 720),
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: details,
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Container(
                          color: tint,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.all(32),
                          child: photo(maxHeight: 460),
                        ),
                      ),
                      Expanded(
                        flex: 3,
                        child: ListView(
                          padding: const EdgeInsets.all(40),
                          children: details,
                        ),
                      ),
                    ],
                  ),
          ),
          Positioned(
            left: 12,
            top: top + 8,
            child: BackButton(
              style: IconButton.styleFrom(
                backgroundColor: colors.surface,
                foregroundColor: colors.onSurface,
                minimumSize: const Size.square(44),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _basis(CardPrice price) => price.count == 1
      ? 'From ${price.countLabel}'
      : 'Middle price of ${price.countLabel}';

  /// Raw first, then by grader, highest score first.
  static int _compareGrades(Grade a, Grade b) {
    final byGrader = (a.grader?.index ?? -1).compareTo(b.grader?.index ?? -1);
    return byGrader != 0 ? byGrader : (b.score ?? 0).compareTo(a.score ?? 0);
  }
}

/// The latest price in large type, with how it has moved. [prices] are newest
/// first, and there must be at least one.
class _TypicalPrice extends StatelessWidget {
  const _TypicalPrice({
    required this.title,
    required this.prices,
    required this.trendLabel,
    required this.note,
  });

  final String title;
  final List<CardPrice> prices;
  final String trendLabel;

  /// What the price is based on.
  final String note;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: text.bodySmall),
        Row(
          children: [
            Expanded(
              child: Text(
                formatCents(prices.first.priceCents),
                style: text.displaySmall,
              ),
            ),
            if (prices.length > 1)
              PriceTrend(
                points: [
                  for (final price in prices)
                    (date: price.date, cents: price.priceCents),
                ],
                label: trendLabel,
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(note, style: text.bodySmall),
      ],
    );
  }
}

/// The grades with prices, in one row that scrolls if it doesn't fit.
class _GradePicker extends StatelessWidget {
  const _GradePicker({
    required this.grades,
    required this.picked,
    required this.onPicked,
  });

  final List<Grade> grades;
  final Grade picked;
  final ValueChanged<Grade> onPicked;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: 8,
        children: [
          for (final grade in grades)
            ChoiceChip(
              label: Text(grade.label),
              selected: grade == picked,
              showCheckmark: false,
              shape: const StadiumBorder(),
              side: BorderSide.none,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              backgroundColor: colors.surfaceContainerHighest,
              selectedColor: colors.onSurface,
              labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: grade == picked
                    ? colors.surface
                    : colors.onSurfaceVariant,
              ),
              onSelected: (_) => onPicked(grade),
            ),
        ],
      ),
    );
  }
}

/// Keeps the add button in reach while the page scrolls.
class _AddBar extends StatelessWidget {
  const _AddBar({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onPressed,
                  icon: const Icon(Icons.add),
                  label: Text(label),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Why there are no listings to show.
class _ListingsProblem extends StatelessWidget {
  const _ListingsProblem({required this.status, required this.cardId});

  final ListingsStatus status;
  final String cardId;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: switch (status) {
        ListingsStatus.signedOut => Row(
          children: [
            const Expanded(
              child: Text('Sign in to see copies for sale on eBay.'),
            ),
            TextButton(
              onPressed: () => context.push(signInPath(from: cardPath(cardId))),
              child: const Text('Sign in'),
            ),
          ],
        ),
        _ => const Text(
          'eBay listings aren’t loading right now. Try again shortly.',
        ),
      },
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({required this.label, required this.cents, this.url});

  final String label;
  final int cents;

  /// Opened in the browser or eBay app when tapped.
  final String? url;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        const Divider(),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.bodyMedium,
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              Text(formatCents(cents), style: text.titleMedium),
              if (url != null) const Icon(Icons.north_east, size: 16),
            ],
          ),
          onTap: url == null
              ? null
              : () => launchUrl(
                  Uri.parse(url!),
                  mode: LaunchMode.externalApplication,
                ),
        ),
      ],
    );
  }
}
