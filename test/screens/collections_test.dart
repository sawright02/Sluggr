import 'package:sluggr/data/mock_pricing_provider.dart';
import 'package:sluggr/data/pricing_provider.dart';
import 'package:sluggr/data/sample_cards.dart';
import 'package:sluggr/main.dart';
import 'package:sluggr/models/card_price.dart';
import 'package:sluggr/models/grade.dart';
import 'package:sluggr/router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../fakes.dart';

void main() {
  late FakeAuthService auth;
  late FakeCollectionRepository repository;
  late ProviderContainer container;

  Future<void> start(
    WidgetTester tester, {
    String path = '/',
    PricingProvider? pricing,
  }) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    container = ProviderContainer(
      retry: (count, error) => null,
      overrides: fakeBackend(
        auth: auth,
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

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> signUp(WidgetTester tester) async {
    await tapText(tester, 'New here? Create an account');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'fan@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'longenough',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();
  }

  setUp(() {
    auth = FakeAuthService();
    repository = FakeCollectionRepository();
  });

  testWidgets('signs up from a card, adds it, and shows the value', (
    tester,
  ) async {
    await start(tester, path: '/cards/${SampleCards.griffey1989}');

    await tapText(tester, 'Add Raw to collection');
    expect(find.text('Sign in to save cards to your collections.'), findsOne);

    await signUp(tester);
    // Back on the card once signed in.
    expect(find.text('Ken Griffey Jr.'), findsOneWidget);

    await tapText(tester, 'Add Raw to collection');
    expect(find.text('New collection name'), findsOneWidget);
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Add Raw');

    expect(find.text('Added to My collection.'), findsOneWidget);
    expect(repository.items.single.quantity, 2);
    expect(repository.items.single.grade, Grade.raw);

    await tapText(tester, 'View');
    expect(find.text('My collection'), findsOneWidget);
    // Two raw copies at the typical asking price of $50.00 each.
    expect(find.text(r'$100.00'), findsNWidgets(2));
    expect(find.text('×2'), findsOneWidget);
  });

  testWidgets('the added message goes away by itself, and works elsewhere', (
    tester,
  ) async {
    auth = FakeAuthService(signedIn: FakeAuthService.user);
    await repository.createCollection('Binder');
    await start(tester, path: '/cards/${SampleCards.griffey1989}');
    Future<void> add() async {
      await tapText(tester, 'Add Raw to collection');
      await tapText(tester, 'Add Raw');
      expect(find.text('Added to Binder.'), findsOneWidget);
    }

    await add();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Added to Binder.'), findsNothing);

    // View still works after leaving the card.
    await add();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tapText(tester, 'View');
    expect(find.text('×2'), findsOneWidget);
  });

  testWidgets('adds to an existing collection at the chosen grade', (
    tester,
  ) async {
    auth = FakeAuthService(signedIn: FakeAuthService.user);
    final binder = await repository.createCollection('Binder');
    await repository.createCollection('Showcase');
    await repository.addCard(
      collectionId: binder.id,
      cardId: SampleCards.jeter1993,
      grade: Grade.graded(Grader.psa, 9),
      quantity: 1,
    );
    await start(tester, path: '/cards/${SampleCards.jeter1993}');

    await tapText(tester, 'PSA 9');
    await tapText(tester, 'Add PSA 9 to collection');
    // The first collection, by name, is picked.
    expect(find.text('Binder'), findsOneWidget);
    await tapText(tester, 'Add PSA 9');

    // Merged with the copy already there.
    expect(repository.items.single.quantity, 2);
  });

  testWidgets('totals a collection and updates as it changes', (tester) async {
    auth = FakeAuthService(signedIn: FakeAuthService.user);
    final binder = await repository.createCollection('Binder');
    Future<void> add(String cardId, Grade grade, int quantity) =>
        repository.addCard(
          collectionId: binder.id,
          cardId: cardId,
          grade: grade,
          quantity: quantity,
        );
    await add(SampleCards.griffey1989, Grade.raw, 2); // 2 × $50
    await add(SampleCards.jeter1993, Grade.graded(Grader.psa, 10), 1); // $900
    await add(SampleCards.mantle1952, Grade.raw, 1); // No price.
    await start(tester, path: '/collections');

    expect(find.text('Binder'), findsOneWidget);
    expect(find.text('4 cards'), findsOneWidget);
    expect(find.text(r'$1,000.00'), findsOneWidget);

    await tapText(tester, 'Binder');
    expect(find.text(r'$1,000.00'), findsOneWidget);
    expect(find.text('1 card with no price, not counted.'), findsOneWidget);
    expect(find.text('No price'), findsOneWidget);

    await tapText(tester, 'Ken Griffey Jr.');
    expect(find.text(r'$50.00 each, typical asking price'), findsOneWidget);
    await tester.tap(find.byTooltip('Add one'));
    await tester.pumpAndSettle();
    expect(find.text(r'$1,050.00'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10)); // Closes the sheet.
    await tester.pumpAndSettle();
    expect(find.text('×3'), findsOneWidget);

    await tapText(tester, 'Derek Jeter');
    await tester.tap(find.byTooltip('Remove card'));
    await tester.pumpAndSettle();
    expect(find.text(r'$150.00'), findsNWidgets(2));
    expect(find.text('Derek Jeter'), findsNothing);
  });

  testWidgets('flags prices that rest on very few listings', (tester) async {
    auth = FakeAuthService(signedIn: FakeAuthService.user);
    final binder = await repository.createCollection('Binder');
    Future<void> add(String cardId, Grade grade, int quantity) =>
        repository.addCard(
          collectionId: binder.id,
          cardId: cardId,
          grade: grade,
          quantity: quantity,
        );
    await add(SampleCards.griffey1989, Grade.graded(Grader.bgs, 9.5), 2);
    await add(SampleCards.jeter1993, Grade.raw, 1); // From 3 listings.
    await add(SampleCards.mantle1952, Grade.raw, 1); // No price.
    await start(tester, path: '/collections/${binder.id}');

    // Still counted: 2 × $200 + $150.
    expect(find.text(r'$550.00'), findsOneWidget);
    expect(
      find.text(
        '2 cards with a rough price, from only 1 or 2 sales or listings.',
      ),
      findsOneWidget,
    );
    expect(find.text('BGS 9.5 · asking · rough price'), findsOneWidget);
    expect(find.textContaining('· rough price'), findsOneWidget);

    await tapText(tester, 'Ken Griffey Jr.');
    expect(find.text('Rough price: from only 1 eBay listing'), findsOne);
    await tapText(tester, 'See prices');
    expect(find.text('Typical asking price'), findsOneWidget);
  });

  testWidgets('counts sold prices first, then asking prices', (tester) async {
    auth = FakeAuthService(signedIn: FakeAuthService.user);
    final binder = await repository.createCollection('Binder');
    for (final card in [SampleCards.griffey1989, SampleCards.jeter1993]) {
      await repository.addCard(
        collectionId: binder.id,
        cardId: card,
        grade: Grade.raw,
        quantity: 1,
      );
    }
    final now = DateTime.now().toUtc();
    await start(
      tester,
      path: '/collections/${binder.id}',
      pricing: MockPricingProvider(
        sold: [
          SoldPrice(
            cardId: SampleCards.griffey1989,
            grade: Grade.raw,
            priceCents: 3100,
            sales: 14,
            since: DateTime(2026, 11, 3),
            date: DateTime(now.year, now.month, now.day),
          ),
        ],
      ),
    );

    // $31 sold and $150 asking.
    expect(find.text(r'$181.00'), findsOneWidget);
    expect(
      find.textContaining(
        '2 cards, at typical sold prices, or asking prices for 1.',
      ),
      findsOneWidget,
    );
    expect(find.text('Raw · sold'), findsOneWidget);
    expect(find.text('Raw · asking'), findsOneWidget);

    await tapText(tester, 'Ken Griffey Jr.');
    expect(find.text(r'$31.00 each, typical sold price'), findsOneWidget);
    await tapText(tester, 'See prices');
    expect(find.text('Typical sold price'), findsOneWidget);
    expect(
      find.text(
        'Middle price of 14 sales since Nov 3, 2026, '
        'on eBay and other marketplaces.',
      ),
      findsOneWidget,
    );
    expect(
      find.text(r'Typical asking price: $50.00, from 3 eBay listings'),
      findsOneWidget,
    );
  });

  testWidgets('says when a sold price is from older sales', (tester) async {
    auth = FakeAuthService(signedIn: FakeAuthService.user);
    final binder = await repository.createCollection('Binder');
    await repository.addCard(
      collectionId: binder.id,
      cardId: SampleCards.griffey1989,
      grade: Grade.raw,
      quantity: 1,
    );
    final now = DateTime.now().toUtc();
    await start(
      tester,
      path: '/collections/${binder.id}',
      pricing: MockPricingProvider(
        sold: [
          SoldPrice(
            cardId: SampleCards.griffey1989,
            grade: Grade.raw,
            priceCents: 3100,
            sales: 1,
            since: DateTime(now.year, now.month, now.day - 150),
            date: DateTime(now.year, now.month, now.day),
          ),
        ],
      ),
    );
    await tapText(tester, 'Ken Griffey Jr.');
    expect(find.text('No sales in the last 90 days'), findsOneWidget);
    expect(find.text('Rough price: from only 1 sale'), findsOneWidget);
    await tapText(tester, 'See prices');
    expect(find.textContaining('None in the last 90 days'), findsOneWidget);
  });

  testWidgets('suggests a collection name that is easy to replace', (
    tester,
  ) async {
    auth = FakeAuthService(signedIn: FakeAuthService.user);
    await start(tester, path: '/cards/${SampleCards.griffey1989}');
    final field = find.widgetWithText(TextField, 'New collection name');
    TextEditingController name() => tester.widget<TextField>(field).controller!;
    void expectSelected() {
      expect(name().text, 'My collection');
      expect(name().selection.textInside(name().text), 'My collection');
      expect(tester.testTextInput.isVisible, isTrue);
    }

    // With no collections yet.
    await tapText(tester, 'Add Raw to collection');
    expectSelected();
    await tester.tap(find.byTooltip('Clear name'));
    await tester.pumpAndSettle();
    expect(name().text, isEmpty);
    expect(find.byTooltip('Clear name'), findsNothing);
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.enterText(field, 'Rookies');
    await tester.pumpAndSettle();
    expect(find.byTooltip('Clear name'), findsOneWidget);
    await tapText(tester, 'Add Raw');
    expect(find.text('Added to Rookies.'), findsOneWidget);

    // Picked from the menu.
    await tapText(tester, 'Add Raw to collection');
    await tapText(tester, 'Rookies');
    await tester.tap(find.text('New collection…').last);
    await tester.pumpAndSettle();
    expectSelected();
  });

  testWidgets('renames a collection', (tester) async {
    auth = FakeAuthService(signedIn: FakeAuthService.user);
    final binder = await repository.createCollection('Binder');
    await start(tester, path: '/collections/${binder.id}');
    Future<void> open() async {
      await tester.tap(find.byTooltip('Collection options'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Rename collection');
    }

    await open();
    // Starts from the old name, all selected.
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.selection.textInside('Binder'), 'Binder');
    await tester.enterText(find.byType(TextField), '  ');
    await tester.pump();
    final save = find.widgetWithText(FilledButton, 'Save');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);

    await tester.enterText(find.byType(TextField), ' Rookies ');
    await tester.pump();
    await tapText(tester, 'Save');
    expect(find.text('Rookies'), findsOneWidget);
    expect(find.text('Binder'), findsNothing);

    // Cancelling, or failing to save, keeps the name.
    await open();
    await tester.enterText(find.byType(TextField), 'Other');
    await tapText(tester, 'Cancel');
    expect(find.text('Rookies'), findsOneWidget);
    await open();
    await tester.enterText(find.byType(TextField), 'Other');
    await tester.pump();
    repository.broken = true;
    await tapText(tester, 'Save');
    expect(find.textContaining('Couldn’t rename it.'), findsOneWidget);
    expect(find.text('Rookies'), findsOneWidget);
    repository.broken = false;

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('My collections'), findsOneWidget);
    expect(find.text('Rookies'), findsOneWidget);
  });

  testWidgets('clears the name when adding or renaming a collection', (
    tester,
  ) async {
    auth = FakeAuthService(signedIn: FakeAuthService.user);
    final binder = await repository.createCollection('Binder');
    final clear = find.byTooltip('Clear name');
    final field = find.byType(TextField);
    String name() => tester.widget<TextField>(field).controller!.text;

    await start(tester, path: '/collections/${binder.id}');
    await tester.tap(find.byTooltip('Collection options'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Rename collection');
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(name(), isEmpty);
    expect(clear, findsNothing);
    expect(tester.testTextInput.isVisible, isTrue);
    final save = find.widgetWithText(FilledButton, 'Save');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.enterText(field, 'Rookies');
    await tester.pump();
    expect(clear, findsOneWidget);
    await tapText(tester, 'Save');
    expect(find.text('Rookies'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tapText(tester, 'New collection');
    expect(clear, findsNothing); // Nothing to clear yet.
    await tester.enterText(field, 'Oops');
    await tester.pump();
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(name(), isEmpty);
    await tester.enterText(field, 'Football');
    await tester.pump();
    await tapText(tester, 'Create');
    expect(find.text('Football'), findsOneWidget);
  });

  testWidgets('deletes a collection after confirming', (tester) async {
    auth = FakeAuthService(signedIn: FakeAuthService.user);
    final binder = await repository.createCollection('Binder');
    await start(tester, path: '/collections/${binder.id}');

    await tester.tap(find.byTooltip('Collection options'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Delete collection');
    await tapText(tester, 'Cancel');
    expect(await repository.collections(), hasLength(1));

    await tester.tap(find.byTooltip('Collection options'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Delete collection');
    await tapText(tester, 'Delete');
    expect(await repository.collections(), isEmpty);
    expect(find.textContaining('No collections yet'), findsOneWidget);
  });

  testWidgets('swipes a collection away after confirming', (tester) async {
    auth = FakeAuthService(signedIn: FakeAuthService.user);
    final binder = await repository.createCollection('Binder');
    await repository.createCollection('Rookies');
    await repository.addCard(
      collectionId: binder.id,
      cardId: SampleCards.griffey1989,
      grade: Grade.raw,
      quantity: 3,
    );
    await start(tester, path: '/collections');
    Future<void> swipe(String name, [double by = -500]) async {
      await tester.drag(find.text(name), Offset(by, 0));
      await tester.pumpAndSettle();
    }

    // The other way does nothing.
    await swipe('Binder', 500);
    expect(find.text('Delete Binder?'), findsNothing);

    await swipe('Binder');
    expect(find.text('Delete Binder?'), findsOneWidget);
    expect(
      find.textContaining('All 3 cards in it will be removed too.'),
      findsOneWidget,
    );
    await tapText(tester, 'Cancel');
    expect(find.text('Binder'), findsOneWidget);
    expect(await repository.collections(), hasLength(2));

    // Failing puts it back.
    await swipe('Binder');
    repository.broken = true;
    await tapText(tester, 'Delete');
    expect(find.textContaining('Couldn’t delete it.'), findsOneWidget);
    expect(find.text('Binder'), findsOneWidget);
    repository.broken = false;

    await swipe('Binder');
    await tapText(tester, 'Delete');
    expect(find.text('Binder'), findsNothing);
    expect(find.text('Rookies'), findsOneWidget);
    expect(repository.items, isEmpty);

    await swipe('Rookies');
    expect(find.textContaining('It has no cards.'), findsOneWidget);
    await tapText(tester, 'Delete');
    expect(find.textContaining('No collections yet'), findsOneWidget);
    expect(await repository.collections(), isEmpty);
  });

  testWidgets('a short swipe leaves a trash can to tap', (tester) async {
    auth = FakeAuthService(signedIn: FakeAuthService.user);
    await repository.createCollection('Binder');
    await repository.createCollection('Rookies');
    await start(tester, path: '/collections');
    final trash = find.byIcon(Icons.delete);
    Future<void> swipe(String name, double by) async {
      await tester.drag(find.text(name), Offset(by, 0));
      await tester.pumpAndSettle();
    }

    // Too short to mean it.
    await swipe('Binder', -40);
    expect(trash, findsNothing);

    await swipe('Binder', -120);
    expect(trash, findsOneWidget);
    expect(find.text('Delete Binder?'), findsNothing);
    // Touching the row puts it back, without opening the collection.
    await tapText(tester, 'Binder');
    expect(trash, findsNothing);
    expect(find.text('My collections'), findsOneWidget);

    // So does swiping it back, or another row, which then shows its own.
    await swipe('Binder', -120);
    await swipe('Binder', 120);
    expect(trash, findsNothing);
    await swipe('Binder', -120);
    await swipe('Rookies', -120);
    expect(trash, findsOneWidget);
    expect(find.byTooltip('Delete Rookies'), findsOneWidget);

    await tester.tap(trash);
    await tester.pumpAndSettle();
    expect(find.text('Delete Rookies?'), findsOneWidget);
    expect(trash, findsOneWidget); // Until answered.
    await tapText(tester, 'Cancel');
    expect(trash, findsNothing);
    expect(await repository.collections(), hasLength(2));

    await swipe('Rookies', -120);
    await tester.tap(trash);
    await tester.pumpAndSettle();
    await tapText(tester, 'Delete');
    expect(find.text('Rookies'), findsNothing);
    expect(await repository.collections(), hasLength(1));

    // A row that isn't swiped still opens.
    await tapText(tester, 'Binder');
    expect(find.text('My collections'), findsNothing);
  });

  testWidgets('creates an empty collection', (tester) async {
    auth = FakeAuthService(signedIn: FakeAuthService.user);
    await start(tester, path: '/collections');

    await tapText(tester, 'New collection');
    await tester.enterText(find.byType(TextField), 'Rookies');
    await tester.pump(); // Enables Create.
    await tapText(tester, 'Create');
    expect(find.text('Rookies'), findsOneWidget);
    expect(find.text('0 cards'), findsOneWidget);
  });

  testWidgets('collections need sign-in, and sign-out leaves them', (
    tester,
  ) async {
    await start(tester);
    await tester.tap(find.text('Collections'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to save cards to your collections.'), findsOne);

    await signUp(tester);
    expect(find.text('My collections'), findsOneWidget);

    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    expect(find.text('fan@example.com'), findsOneWidget);
    await tapText(tester, 'Sign out');
    expect(find.text('What’s your card worth?'), findsOne);
    expect(auth.currentUser, isNull);
  });

  testWidgets('shows sign-in errors and the confirm-email step', (
    tester,
  ) async {
    auth = FakeAuthService(confirmEmail: true);
    await start(tester, path: '/sign-in');

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'fan@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'wrong',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Invalid login credentials'), findsOneWidget);

    await signUp(tester);
    expect(find.textContaining('We sent a link to fan@example.com'), findsOne);
    // Back to signing in, since the account isn't confirmed yet.
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });

  testWidgets('says when collections fail to load', (tester) async {
    auth = FakeAuthService(signedIn: FakeAuthService.user);
    repository.broken = true;
    await start(tester, path: '/collections');
    expect(find.textContaining('aren’t loading right now'), findsOneWidget);
  });
}
