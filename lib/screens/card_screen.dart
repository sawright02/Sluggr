import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/card_catalog.dart';
import '../data/providers.dart';
import '../format.dart';
import '../models/grade.dart';
import '../router.dart';
import 'add_to_collection_sheet.dart';
import 'card_image.dart';
import 'card_tile.dart';
import 'page_body.dart';

class CardScreen extends ConsumerWidget {
  const CardScreen({required this.cardId, super.key});

  final String cardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = ref.watch(cardProvider(cardId));
    final prices = ref.watch(cardPricesProvider(cardId));
    return Scaffold(
      appBar: AppBar(title: const Text('Card prices')),
      body: PageBody(
        child: switch ((entry, prices)) {
          (AsyncData(value: null), _) => const PageMessage(
            'This card isn’t in the catalog.',
          ),
          (AsyncValue(value: final entry?), AsyncValue(value: final prices?)) =>
            _CardPrices(entry: entry, prices: prices),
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
    final text = Theme.of(context).textTheme;
    final CardPrices(:listings, :asking, :listingsStatus) = widget.prices;
    final grades = {
      for (final price in asking) price.grade,
      for (final listing in listings) listing.grade,
    }.toList()..sort(_compareGrades);
    final grade = grades.contains(_picked) ? _picked : grades.firstOrNull;
    final gradeListings = listings.where((l) => l.grade == grade).toList()
      ..sort((a, b) => a.priceCents.compareTo(b.priceCents));
    final gradeAsking = asking.where((p) => p.grade == grade).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CardImage(
              url: widget.entry.card.imageUrl,
              width: 120,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.entry.card.player, style: text.headlineMedium),
                  Text(widget.entry.description, style: text.bodyLarge),
                  if (widget.entry.card.imageUrl != null) ...[
                    const SizedBox(height: 8),
                    Text('Photo from an eBay listing', style: text.bodySmall),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonalIcon(
            onPressed: () => addToCollection(
              context,
              ref,
              cardId: widget.entry.card.id,
              grade: grade,
            ),
            icon: const Icon(Icons.add),
            label: Text(
              grade == null
                  ? 'Add to collection'
                  : 'Add ${grade.label} to collection',
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (grade == null) ...[
          const PageMessage('No prices for this card yet.'),
          if (listingsStatus != ListingsStatus.loaded)
            _ListingsProblem(
              status: listingsStatus,
              cardId: widget.entry.card.id,
            ),
        ] else ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in grades)
                ChoiceChip(
                  label: Text(option.label),
                  selected: option == grade,
                  onSelected: (_) => setState(() => _picked = option),
                ),
            ],
          ),
          const SizedBox(height: 24),
          if (gradeAsking.firstOrNull case final latest?) ...[
            Text('Typical asking price', style: text.labelLarge),
            Text(formatCents(latest.priceCents), style: text.displaySmall),
            Text(
              '${latest.listings == 1 ? 'From 1 eBay listing' : 'Middle price of ${latest.listings} eBay listings'}'
              ' · ${formatDate(latest.date)}',
            ),
            Text(
              'Cards usually sell for less than they list for.',
              style: text.bodySmall,
            ),
            const SizedBox(height: 24),
          ],
          Text('For sale now', style: text.titleLarge),
          if (listingsStatus != ListingsStatus.loaded)
            _ListingsProblem(
              status: listingsStatus,
              cardId: widget.entry.card.id,
            )
          else ...[
            Text(
              'Buy It Now listings on eBay. Prices don’t include shipping.',
              style: text.bodySmall,
            ),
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
          const SizedBox(height: 24),
          Text('Asking price history', style: text.titleLarge),
          Text(
            'The typical asking price on each day this card was looked up.',
            style: text.bodySmall,
          ),
          if (gradeAsking.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text('No ${grade.label} prices saved yet.'),
            ),
          for (final price in gradeAsking)
            _PriceRow(label: formatDate(price.date), cents: price.priceCents),
        ],
      ],
    );
  }

  /// Raw first, then by grader, highest score first.
  static int _compareGrades(Grade a, Grade b) {
    final byGrader = (a.grader?.index ?? -1).compareTo(b.grader?.index ?? -1);
    return byGrader != 0 ? byGrader : (b.score ?? 0).compareTo(a.score ?? 0);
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
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: Text(
        formatCents(cents),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      onTap: url == null
          ? null
          : () => launchUrl(
              Uri.parse(url!),
              mode: LaunchMode.externalApplication,
            ),
    );
  }
}
