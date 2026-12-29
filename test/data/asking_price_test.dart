import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sluggr/data/pricing_provider.dart';
import 'package:sluggr/data/providers.dart';
import 'package:sluggr/models/active_listing.dart';
import 'package:sluggr/models/card_price.dart';
import 'package:sluggr/models/grade.dart';

import '../fakes.dart';

/// Saves a $60 raw price for today when listings are fetched, as the
/// ebay-listings function does.
class _SavingPricing implements PricingProvider {
  _SavingPricing(this.saved, {this.broken = false, this.sold = const []});

  List<AskingPrice> saved;
  final bool broken;
  final List<SoldPrice> sold;
  var lookups = 0;

  @override
  bool get listingsNeedSignIn => true;

  @override
  Future<List<ActiveListing>> activeListings(String cardId) async {
    lookups++;
    if (broken) throw Exception('eBay down');
    saved = [_price(6000, _today), ...saved];
    return const [];
  }

  @override
  Future<List<AskingPrice>> askingPrices(String cardId) async => saved;

  @override
  Future<List<SoldPrice>> soldPrices(String cardId) async => sold;
}

DateTime get _today {
  final now = DateTime.now().toUtc();
  return DateTime(now.year, now.month, now.day);
}

AskingPrice _price(int cents, DateTime date) => AskingPrice(
  cardId: 'card',
  grade: Grade.raw,
  priceCents: cents,
  listings: 3,
  date: date,
);

void main() {
  Future<int?> value(PricingProvider pricing, {Grade grade = Grade.raw}) async {
    final container = ProviderContainer(
      retry: (count, error) => null,
      overrides: fakeBackend(pricing: pricing),
    );
    addTearDown(container.dispose);
    final provider = cardValueProvider(('card', grade));
    container.listen(provider, (_, _) {});
    return (await container.read(provider.future))?.priceCents;
  }

  test('uses a price saved today without asking eBay', () async {
    final pricing = _SavingPricing([_price(5000, _today)]);
    expect(await value(pricing), 5000);
    expect(pricing.lookups, 0);
  });

  test('looks up a card whose price is missing or old', () async {
    final missing = _SavingPricing([]);
    expect(await value(missing), 6000);
    expect(missing.lookups, 1);

    final old = _SavingPricing([_price(5000, DateTime(2020))]);
    expect(await value(old), 6000);
    expect(old.lookups, 1);
  });

  test('keeps the old price when eBay fails', () async {
    final pricing = _SavingPricing([
      _price(5000, DateTime(2020)),
    ], broken: true);
    expect(await value(pricing), 5000);
  });

  test('has no value at a grade with no price', () async {
    final pricing = _SavingPricing([_price(5000, _today)]);
    expect(await value(pricing, grade: Grade.graded(Grader.psa, 10)), isNull);
  });

  SoldPrice sold(int cents, int daysAgo) => SoldPrice(
    cardId: 'card',
    grade: Grade.raw,
    priceCents: cents,
    sales: 5,
    since: DateTime(2026, 12),
    date: _today.subtract(Duration(days: daysAgo)),
  );

  test('uses a sold price over an asking price, without eBay', () async {
    final pricing = _SavingPricing(
      [_price(5000, DateTime(2020))],
      sold: [sold(3000, 0), sold(2500, 1)],
    );
    expect(await value(pricing), 3000);
    expect(pricing.lookups, 0);
  });

  test('goes back to asking prices once sold prices are old', () async {
    final asking = [_price(5000, _today)];
    expect(await value(_SavingPricing(asking, sold: [sold(3000, 13)])), 3000);
    expect(await value(_SavingPricing(asking, sold: [sold(3000, 30)])), 5000);
  });

  test('uses sold prices only at their own grade', () async {
    final pricing = _SavingPricing([], broken: true, sold: [sold(3000, 0)]);
    expect(await value(pricing, grade: Grade.graded(Grader.psa, 10)), isNull);
  });

  test('knows a sold price from older sales', () {
    SoldPrice since(DateTime since) => SoldPrice(
      cardId: 'card',
      grade: Grade.raw,
      priceCents: 100,
      sales: 1,
      since: since,
      date: DateTime(2026, 12, 29),
    );
    expect(since(DateTime(2026, 9, 30)).isFromOlderSales, isFalse);
    expect(since(DateTime(2026, 9, 29)).isFromOlderSales, isTrue);
  });

  test('reads a sold price’s database row', () {
    final price = SoldPrice.fromJson({
      'card_id': 'card',
      'grade': 'raw',
      'price_cents': 413,
      'sales': 2,
      'since': '2026-12-01',
      'date': '2026-12-29',
    });
    expect(price.since, DateTime(2026, 12));
    expect(price.isRough, isTrue);
    expect(price.countLabel, '2 sales');
    expect(price.isFromOlderSales, isFalse);
  });

  test('reads a database row', () {
    final price = AskingPrice.fromJson({
      'card_id': 'card',
      'grade': 'psa-10',
      'price_cents': 95001,
      'listings': 2,
      'date': '2026-12-21',
    });
    expect(price.grade, Grade.graded(Grader.psa, 10));
    expect(price.date, DateTime(2026, 12, 21));
    expect(price.isRough, isTrue); // Only two listings.
  });
}
