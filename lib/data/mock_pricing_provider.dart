import '../models/active_listing.dart';
import '../models/card_price.dart';
import '../models/grade.dart';
import 'pricing_provider.dart';
import 'sample_cards.dart';

/// Made-up prices, for tests. They do not reflect what any card is worth.
class MockPricingProvider implements PricingProvider {
  const MockPricingProvider({this.sold = const []});

  /// Sold prices to return, newest first. None unless a test needs them.
  final List<SoldPrice> sold;

  @override
  bool get listingsNeedSignIn => false;

  static const _baseCents = {
    SampleCards.trout2011: 20000,
    SampleCards.trout2011Gold: 60000,
    SampleCards.acuna2018: 2500,
    SampleCards.griffey1989: 5000,
    SampleCards.jeter1993: 15000,
    // SampleCards.mantle1952 has no prices, to exercise the empty state.
  };

  static final _gradeMultipliers = {
    Grade.raw: 1,
    Grade.graded(Grader.psa, 9): 2,
    Grade.graded(Grader.psa, 10): 6,
    Grade.graded(Grader.bgs, 9.5): 4,
  };

  @override
  Future<List<ActiveListing>> activeListings(String cardId) async {
    final base = _baseCents[cardId];
    if (base == null) return const [];
    return [
      for (final MapEntry(key: grade, value: multiplier)
          in _gradeMultipliers.entries)
        // No PSA 10 listings, so one grade has a price but nothing for sale.
        if (grade != Grade.graded(Grader.psa, 10))
          for (final (index, percent) in [98, 110, 125].indexed)
            ActiveListing(
              title: 'Sample ${grade.label} listing ${index + 1}',
              grade: grade,
              priceCents: base * multiplier * percent ~/ 100,
            ),
    ];
  }

  @override
  Future<List<AskingPrice>> askingPrices(String cardId) async {
    final base = _baseCents[cardId];
    if (base == null) return const [];
    return [
      for (final MapEntry(key: grade, value: multiplier)
          in _gradeMultipliers.entries)
        for (final (index, percent) in [100, 96, 104, 91, 88].indexed)
          AskingPrice(
            cardId: cardId,
            grade: grade,
            // BGS 9.5 has too few to be a typical price.
            listings: grade == Grade.graded(Grader.bgs, 9.5) ? 1 : 3,
            priceCents: base * multiplier * percent ~/ 100,
            date: DateTime(2026, 12 - index, 10),
          ),
    ];
  }

  @override
  Future<List<SoldPrice>> soldPrices(String cardId) async => [
    for (final price in sold)
      if (price.cardId == cardId) price,
  ];
}
