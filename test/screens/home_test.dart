import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sluggr/data/sample_cards.dart';
import 'package:sluggr/main.dart';
import 'package:sluggr/models/grade.dart';

import '../fakes.dart';

void main() {
  late FakeCollectionRepository repository;

  Future<void> start(WidgetTester tester, {bool signedIn = true}) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (count, error) => null,
        overrides: fakeBackend(
          auth: FakeAuthService(
            signedIn: signedIn ? FakeAuthService.user : null,
          ),
          collections: repository,
        ),
        child: const SluggrApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  setUp(() => repository = FakeCollectionRepository());

  testWidgets('shows the value of every collection, best cards first', (
    tester,
  ) async {
    final binder = await repository.createCollection('Binder');
    final showcase = await repository.createCollection('Showcase');
    for (final (collection, card, grade, quantity) in [
      (binder, SampleCards.griffey1989, Grade.raw, 2), // 2 × $50
      (binder, SampleCards.mantle1952, Grade.raw, 1), // No price.
      (
        showcase,
        SampleCards.jeter1993,
        Grade.graded(Grader.psa, 10),
        1,
      ), // $900
    ]) {
      await repository.addCard(
        collectionId: collection.id,
        cardId: card,
        grade: grade,
        quantity: quantity,
      );
    }
    await start(tester);

    expect(find.text(r'$1,000.00'), findsOneWidget);
    expect(find.text('4 cards, at typical eBay asking prices'), findsOneWidget);
    expect(find.text('1 card with no price, not counted'), findsOneWidget);
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Derek Jeter'), lessThan(top('Ken Griffey Jr.')));
    expect(top('Ken Griffey Jr.'), lessThan(top('Mickey Mantle')));

    // A card opens, and going back returns here.
    await tap(tester, find.text('Derek Jeter'));
    expect(find.text('Typical asking price'), findsOneWidget);
    await tap(tester, find.byType(BackButton));
    expect(find.text('Most valuable'), findsOneWidget);

    await tap(tester, find.text('See all'));
    expect(find.text('My collections'), findsOneWidget);
  });

  testWidgets('the search icon leads to search and back', (tester) async {
    final binder = await repository.createCollection('Binder');
    await repository.addCard(
      collectionId: binder.id,
      cardId: SampleCards.griffey1989,
      grade: Grade.raw,
      quantity: 1,
    );
    await start(tester);

    await tap(tester, find.byTooltip('Search'));
    // Ready to type.
    expect(tester.testTextInput.isVisible, isTrue);
    await tap(tester, find.byType(BackButton));
    expect(find.text('Most valuable'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('helps someone with no cards look one up', (tester) async {
    await start(tester);
    expect(find.text('What’s your card worth?'), findsOneWidget);
    expect(find.text('Sign in to see your cards'), findsNothing);

    await tap(tester, find.text('Griffey 1989'));
    expect(find.text('Ken Griffey Jr.'), findsOneWidget);
    // An example shows results, so the keyboard stays out of the way.
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('offers sign-in when signed out', (tester) async {
    await start(tester, signedIn: false);
    await tap(tester, find.text('Sign in to see your cards'));
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });

  testWidgets('says when cards fail to load', (tester) async {
    repository.broken = true;
    await start(tester);
    expect(find.textContaining('Your cards aren’t loading'), findsOneWidget);
    expect(find.byTooltip('Search'), findsOneWidget);
  });
}
