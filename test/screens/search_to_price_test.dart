import 'package:card_price_app/data/pricing_provider.dart';
import 'package:card_price_app/data/providers.dart';
import 'package:card_price_app/main.dart';
import 'package:card_price_app/models/active_listing.dart';
import 'package:card_price_app/models/price_point.dart';
import 'package:card_price_app/router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../fakes.dart';

class _BrokenPricing implements PricingProvider {
  @override
  Future<List<ActiveListing>> activeListings(String cardId) async =>
      throw Exception('down');

  @override
  Future<List<PricePoint>> soldHistory(String cardId) async =>
      throw Exception('down');
}

void main() {
  Future<void> search(WidgetTester tester, String query) async {
    await tester.enterText(find.byType(TextField), query);
    await tester.pumpAndSettle();
  }

  testWidgets('search, open a card, change grade, go back', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(overrides: fakeBackend(), child: const CardPriceApp()),
    );
    await tester.pumpAndSettle();

    await search(tester, 'griffey');
    await tester.tap(find.text('Ken Griffey Jr.'));
    await tester.pumpAndSettle();
    // Last sold, and the newest row in the history.
    expect(find.text(r'$50.00'), findsNWidgets(2));
    expect(find.text('Sample Raw listing 1'), findsOneWidget);

    await tester.tap(find.text('PSA 10'));
    await tester.pumpAndSettle();
    expect(find.text(r'$300.00'), findsNWidgets(2));
    expect(find.text('No PSA 10 copies for sale.'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('1989 Upper Deck #1'), findsOneWidget);
  });

  testWidgets('says when nothing matches', (tester) async {
    await tester.pumpWidget(
      ProviderScope(overrides: fakeBackend(), child: const CardPriceApp()),
    );
    await search(tester, 'zzz');
    expect(find.text('No cards match “zzz”.'), findsOneWidget);
  });

  testWidgets('says when a card has no prices', (tester) async {
    await tester.pumpWidget(
      ProviderScope(overrides: fakeBackend(), child: const CardPriceApp()),
    );
    await search(tester, 'mantle');
    await tester.tap(find.text('Mickey Mantle'));
    await tester.pumpAndSettle();
    expect(find.text('No prices for this card yet.'), findsOneWidget);
  });

  testWidgets('says when a linked card does not exist', (tester) async {
    final container = ProviderContainer(overrides: fakeBackend());
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const CardPriceApp(),
      ),
    );
    container.read(routerProvider).go('/cards/nope');
    await tester.pumpAndSettle();
    expect(find.text('This card isn’t in the catalog.'), findsOneWidget);
  });

  testWidgets('says when prices fail to load', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (count, error) => null,
        overrides: [
          ...fakeBackend(),
          pricingProvider.overrideWithValue(_BrokenPricing()),
        ],
        child: const CardPriceApp(),
      ),
    );
    await search(tester, 'griffey');
    await tester.tap(find.text('Ken Griffey Jr.'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Prices aren’t loading'), findsOneWidget);
  });
}
