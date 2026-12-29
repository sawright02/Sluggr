import 'package:sluggr/data/mock_pricing_provider.dart';
import 'package:sluggr/data/pricing_provider.dart';
import 'package:sluggr/data/sample_cards.dart';
import 'package:sluggr/main.dart';
import 'package:sluggr/models/active_listing.dart';
import 'package:sluggr/models/card_price.dart';
import 'package:sluggr/models/grade.dart';
import 'package:sluggr/router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../fakes.dart';

/// Like the eBay provider: listings need sign-in. Saved prices are samples.
class _LivePricing implements PricingProvider {
  _LivePricing({this.listings = const [], this.broken = false});

  final List<ActiveListing> listings;
  final bool broken;
  var calls = 0;

  @override
  bool get listingsNeedSignIn => true;

  @override
  Future<List<ActiveListing>> activeListings(String cardId) async {
    calls++;
    if (broken) throw Exception('eBay down');
    return listings;
  }

  @override
  Future<List<AskingPrice>> askingPrices(String cardId) =>
      const MockPricingProvider().askingPrices(cardId);

  @override
  Future<List<SoldPrice>> soldPrices(String cardId) async => const [];
}

void main() {
  Future<void> openGriffey(
    WidgetTester tester, {
    required FakeAuthService auth,
    required _LivePricing pricing,
  }) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      retry: (count, error) => null,
      overrides: fakeBackend(auth: auth, pricing: pricing),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const SluggrApp()),
    );
    container.read(routerProvider).go('/cards/${SampleCards.griffey1989}');
    await tester.pumpAndSettle();
  }

  testWidgets('asks signed-out users to sign in for listings', (tester) async {
    final pricing = _LivePricing();
    await openGriffey(tester, auth: FakeAuthService(), pricing: pricing);

    expect(find.text('Sign in to see copies for sale on eBay.'), findsOne);
    expect(pricing.calls, 0);
    // Saved prices still show.
    expect(find.text('Typical asking price'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to save cards to your collections.'), findsOne);
  });

  testWidgets('shows live listings by grade, cheapest first', (tester) async {
    final pricing = _LivePricing(
      listings: [
        ActiveListing(
          title: 'Griffey PSA 9',
          grade: Grade.graded(Grader.psa, 9),
          priceCents: 12000,
          url: 'https://www.ebay.com/itm/1',
        ),
        const ActiveListing(
          title: 'Griffey raw, pricier',
          grade: Grade.raw,
          priceCents: 7000,
          url: 'https://www.ebay.com/itm/2',
        ),
        const ActiveListing(
          title: 'Griffey raw, cheaper',
          grade: Grade.raw,
          priceCents: 4500,
          url: 'https://www.ebay.com/itm/3',
        ),
        ActiveListing(
          title: 'Griffey SGC 8',
          grade: Grade.graded(Grader.sgc, 8),
          priceCents: 9000,
        ),
      ],
    );
    await openGriffey(
      tester,
      auth: FakeAuthService(signedIn: FakeAuthService.user),
      pricing: pricing,
    );

    final titles = tester
        .widgetList<Text>(find.textContaining('Griffey raw'))
        .map((t) => t.data)
        .toList();
    expect(titles, ['Griffey raw, cheaper', 'Griffey raw, pricier']);
    expect(find.text(r'$45.00'), findsOneWidget);
    expect(find.text('Griffey PSA 9'), findsNothing);

    // A grade only eBay has still gets a chip.
    await tester.tap(find.widgetWithText(ChoiceChip, 'SGC 8'));
    await tester.pumpAndSettle();
    expect(find.text('Griffey SGC 8'), findsOneWidget);
    expect(find.text('No SGC 8 prices saved yet.'), findsOneWidget);
  });

  testWidgets('keeps showing saved prices when eBay fails', (tester) async {
    await openGriffey(
      tester,
      auth: FakeAuthService(signedIn: FakeAuthService.user),
      pricing: _LivePricing(broken: true),
    );
    expect(find.textContaining('eBay listings aren’t loading'), findsOne);
    expect(find.text('Typical asking price'), findsOneWidget);
  });
}
