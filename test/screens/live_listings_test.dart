import 'package:sluggr/data/mock_pricing_provider.dart';
import 'package:sluggr/data/pricing_provider.dart';
import 'package:sluggr/data/providers.dart';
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

  group('a found card with no saved price', () {
    Future<_SavingPricing> search(
      WidgetTester tester, {
      required bool signedIn,
      bool broken = false,
      int cents = 6000,
    }) async {
      final pricing = _SavingPricing(broken: broken, cents: cents);
      final container = ProviderContainer(
        retry: (count, error) => null,
        overrides: fakeBackend(
          auth: FakeAuthService(
            signedIn: signedIn ? FakeAuthService.user : null,
          ),
          pricing: pricing,
        ),
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const SluggrApp(),
        ),
      );
      container.read(routerProvider).go('/search?q=griffey');
      await tester.pumpAndSettle();
      return pricing;
    }

    testWidgets('is looked up once', (tester) async {
      final pricing = await search(tester, signedIn: true);
      expect(find.text('Checking price…'), findsOneWidget);
      expect(pricing.calls, 0); // Not until it has stayed on screen.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text(r'$60.00'), findsOneWidget);
      expect(find.text('No price yet'), findsNothing);
      expect(pricing.calls, 1);
    });

    testWidgets('says so if there are no listings or eBay fails', (
      tester,
    ) async {
      final pricing = await search(tester, signedIn: true, broken: true);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('No price yet'), findsOneWidget);
      expect(pricing.calls, 1);
    });

    testWidgets('waits its turn, four at a time', (tester) async {
      final pricing = _SlowPricing();
      final container = ProviderContainer(
        retry: (count, error) => null,
        overrides: fakeBackend(
          auth: FakeAuthService(signedIn: FakeAuthService.user),
          pricing: pricing,
        ),
      );
      addTearDown(container.dispose);
      for (var i = 0; i < 10; i++) {
        container.listen(priceLookupProvider('card $i'), (_, _) {});
      }
      await tester.pump(const Duration(milliseconds: 500));
      expect(pricing.running, 4);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 5));
      expect(pricing.most, 4);
      expect(pricing.calls, 10);
      expect(pricing.running, 0);
    });

    testWidgets('isn’t looked up when signed out', (tester) async {
      final pricing = await search(tester, signedIn: false);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('No price yet'), findsOneWidget);
      expect(pricing.calls, 0);
    });
  });
}

class _SlowPricing extends _LivePricing {
  var running = 0;
  var most = 0;

  @override
  Future<List<ActiveListing>> activeListings(String cardId) async {
    running++;
    if (running > most) most = running;
    await Future<void>.delayed(const Duration(seconds: 2));
    running--;
    return super.activeListings(cardId);
  }
}

/// Has no price until listings are fetched, as for a card nobody has opened.
class _SavingPricing extends _LivePricing {
  _SavingPricing({super.broken, required this.cents});

  final int cents;
  final _saved = <AskingPrice>[];

  @override
  Future<List<ActiveListing>> activeListings(String cardId) async {
    final listings = await super.activeListings(cardId);
    _saved.add(
      AskingPrice(
        cardId: cardId,
        grade: Grade.raw,
        priceCents: cents,
        listings: 3,
        date: DateTime(2026, 12, 30),
      ),
    );
    return listings;
  }

  @override
  Future<List<AskingPrice>> askingPrices(String cardId) async => [..._saved];
}
