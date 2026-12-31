import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sluggr/data/mock_pricing_provider.dart';
import 'package:sluggr/data/sample_cards.dart';
import 'package:sluggr/main.dart';
import 'package:sluggr/models/card_price.dart';
import 'package:sluggr/models/grade.dart';
import 'package:sluggr/router.dart';

import '../fakes.dart';

/// Asking prices that can go up while the app is open.
class _ChangingPrices extends MockPricingProvider {
  int times = 1;

  @override
  Future<List<AskingPrice>> askingPrices(String cardId) async => [
    for (final price in await super.askingPrices(cardId))
      AskingPrice(
        cardId: price.cardId,
        grade: price.grade,
        listings: price.listings,
        priceCents: price.priceCents * times,
        date: price.date,
      ),
  ];
}

void main() {
  late FakeCollectionRepository repository;
  late _ChangingPrices pricing;

  setUp(() {
    repository = FakeCollectionRepository();
    pricing = _ChangingPrices();
  });

  Future<void> start(
    WidgetTester tester,
    String path, {
    bool signedIn = true,
  }) async {
    final container = ProviderContainer(
      retry: (count, error) => null,
      overrides: fakeBackend(
        auth: FakeAuthService(signedIn: signedIn ? FakeAuthService.user : null),
        collections: repository,
        pricing: pricing,
      ),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const SluggrApp()),
    );
    container.read(routerProvider).go(path);
    await tester.pumpAndSettle();
  }

  Future<void> pull(WidgetTester tester) async {
    await tester.flingFrom(const Offset(400, 250), const Offset(0, 300), 1000);
    await tester.pumpAndSettle();
    expect(find.byType(RefreshProgressIndicator), findsNothing);
  }

  Future<String> addGriffey() async {
    final binder = await repository.createCollection('Binder');
    await repository.addCard(
      collectionId: binder.id,
      cardId: SampleCards.griffey1989,
      grade: Grade.raw,
      quantity: 1,
    );
    return binder.id;
  }

  for (final page in ['home', 'collections', 'collection']) {
    testWidgets('pulling the $page page loads new prices', (tester) async {
      final id = await addGriffey();
      await start(tester, switch (page) {
        'home' => '/',
        'collections' => '/collections',
        _ => '/collections/$id',
      });
      expect(find.textContaining(r'$50.00'), findsWidgets);

      pricing.times = 2;
      await pull(tester);
      expect(find.textContaining(r'$100.00'), findsWidgets);
      expect(find.textContaining(r'$50.00'), findsNothing);
    });

    testWidgets('failing to refresh the $page page keeps what it shows', (
      tester,
    ) async {
      final id = await addGriffey();
      await start(tester, switch (page) {
        'home' => '/',
        'collections' => '/collections',
        _ => '/collections/$id',
      });
      repository.broken = true;
      await pull(tester);
      expect(find.textContaining('Couldn’t refresh.'), findsOneWidget);
      expect(find.textContaining(r'$50.00'), findsWidgets);
    });
  }

  testWidgets('empty pages pick up cards added elsewhere', (tester) async {
    await start(tester, '/collections');
    expect(find.textContaining('No collections yet'), findsOneWidget);
    await addGriffey();
    await pull(tester);
    expect(find.text('Binder'), findsOneWidget);
  });

  testWidgets('home without cards picks up cards added elsewhere', (
    tester,
  ) async {
    await start(tester, '/');
    expect(find.text('What’s your card worth?'), findsOneWidget);
    await addGriffey();
    await pull(tester);
    expect(find.text('Most valuable'), findsOneWidget);
  });

  testWidgets('a page that failed to load can be pulled', (tester) async {
    await addGriffey();
    repository.broken = true;
    await start(tester, '/collections');
    expect(find.textContaining('Pull down to try again'), findsOneWidget);
    repository.broken = false;
    await pull(tester);
    expect(find.text('Binder'), findsOneWidget);
  });

  testWidgets('nothing to refresh when signed out', (tester) async {
    await start(tester, '/', signedIn: false);
    expect(find.byType(RefreshIndicator), findsNothing);
  });
}
