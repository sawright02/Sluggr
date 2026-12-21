import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sluggr/data/pricing_provider.dart';
import 'package:sluggr/data/providers.dart';
import 'package:sluggr/models/active_listing.dart';
import 'package:sluggr/models/asking_price.dart';
import 'package:sluggr/models/grade.dart';

import '../fakes.dart';

/// Saves a $60 raw price for today when listings are fetched, as the
/// ebay-listings function does.
class _SavingPricing implements PricingProvider {
  _SavingPricing(this.saved, {this.broken = false});

  List<AskingPrice> saved;
  final bool broken;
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
