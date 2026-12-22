import 'asking_price.dart';

/// What something was worth on one day.
typedef ValuePoint = ({DateTime date, int cents});

/// The total value of some cards on each day any was priced, newest first.
/// Each card's [prices] are newest first, and there must be at least one. A
/// card not priced on a day counts at its last price before it. Starts once
/// every card has a price, or a card's first price would look like a rise.
List<ValuePoint> valueHistory(
  List<({int quantity, List<AskingPrice> prices})> cards,
) {
  if (cards.isEmpty) return const [];
  final start = cards
      .map((card) => card.prices.last.date)
      .reduce((a, b) => a.isAfter(b) ? a : b);
  final dates = {
    for (final card in cards)
      for (final price in card.prices)
        if (!price.date.isBefore(start)) price.date,
  }.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final date in dates)
      (
        date: date,
        cents: cards.fold(
          0,
          (sum, card) =>
              sum +
              card.quantity *
                  card.prices
                      .firstWhere((p) => !p.date.isAfter(date))
                      .priceCents,
        ),
      ),
  ];
}
