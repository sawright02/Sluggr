import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/card_catalog.dart';
import '../data/providers.dart';
import '../format.dart';
import '../models/grade.dart';
import 'add_to_collection_sheet.dart';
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
    final (:listings, :sales) = widget.prices;
    final grades = {
      for (final sale in sales) sale.grade,
      for (final listing in listings) listing.grade,
    }.toList()..sort(_compareGrades);
    final grade = grades.contains(_picked) ? _picked : grades.firstOrNull;
    final gradeListings = listings.where((l) => l.grade == grade).toList()
      ..sort((a, b) => a.priceCents.compareTo(b.priceCents));
    final gradeSales = sales.where((s) => s.grade == grade).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(widget.entry.card.player, style: text.headlineMedium),
        Text(widget.entry.description, style: text.bodyLarge),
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
        if (grade == null)
          const PageMessage('No prices for this card yet.')
        else ...[
          const Text('Sample data. These are not real prices.'),
          const SizedBox(height: 16),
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
          if (gradeSales.firstOrNull case final latest?) ...[
            Text('Last sold', style: text.labelLarge),
            Text(formatCents(latest.priceCents), style: text.displaySmall),
            Text(formatDate(latest.date)),
            const SizedBox(height: 24),
          ],
          Text('For sale now', style: text.titleLarge),
          if (gradeListings.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text('No ${grade.label} copies for sale.'),
            ),
          for (final listing in gradeListings)
            _PriceRow(label: listing.title, cents: listing.priceCents),
          const SizedBox(height: 24),
          Text('Sold history', style: text.titleLarge),
          if (gradeSales.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text('No ${grade.label} sales recorded.'),
            ),
          for (final sale in gradeSales)
            _PriceRow(label: formatDate(sale.date), cents: sale.priceCents),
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

class _PriceRow extends StatelessWidget {
  const _PriceRow({required this.label, required this.cents});

  final String label;
  final int cents;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      trailing: Text(
        formatCents(cents),
        style: Theme.of(context).textTheme.titleMedium,
      ),
    );
  }
}
