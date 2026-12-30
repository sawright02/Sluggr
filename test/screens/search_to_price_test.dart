import 'package:sluggr/data/card_catalog.dart';
import 'package:sluggr/data/mock_card_catalog.dart';
import 'package:sluggr/data/pricing_provider.dart';
import 'package:sluggr/main.dart';
import 'package:sluggr/models/active_listing.dart';
import 'package:sluggr/models/card_price.dart';
import 'package:sluggr/router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../fakes.dart';

class _BrokenPricing implements PricingProvider {
  @override
  bool get listingsNeedSignIn => false;

  @override
  Future<List<ActiveListing>> activeListings(String cardId) async =>
      throw Exception('down');

  @override
  Future<List<AskingPrice>> askingPrices(String cardId) async =>
      throw Exception('down');

  @override
  Future<List<SoldPrice>> soldPrices(String cardId) async => const [];
}

/// The sample catalog, but needing sign-in to search, like the live one.
class _SignInCatalog implements CardCatalog {
  static const _sample = MockCardCatalog();
  var searches = 0;

  /// Searches that fail before searching works.
  var failures = 0;

  @override
  bool get searchNeedsSignIn => true;

  @override
  Future<SearchResults> search(String query) async {
    searches++;
    if (failures > 0) {
      failures--;
      throw Exception('eBay is down');
    }
    if (query == 'grifey') {
      return SearchResults(
        (await _sample.search('griffey')).cards,
        close: true,
      );
    }
    return _sample.search(query);
  }

  @override
  Future<List<CatalogEntry>> identify(String photoText) =>
      _sample.identify(photoText);

  @override
  Future<CatalogEntry?> find(String cardId) => _sample.find(cardId);
}

void main() {
  /// Opens search from the start page, unless it is open already.
  Future<void> openSearch(WidgetTester tester) async {
    await tester.pumpAndSettle();
    if (find.byType(TextField).evaluate().isNotEmpty) return;
    await tester.tap(find.text('Player, year, set or number'));
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester, String query) async {
    await openSearch(tester);
    await tester.enterText(find.byType(TextField), query);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
  }

  testWidgets('search, open a card, change grade, go back', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(overrides: fakeBackend(), child: const SluggrApp()),
    );
    await tester.pumpAndSettle();

    await search(tester, 'griffey');
    expect(find.text('1 card for “griffey”'), findsOneWidget);
    expect(find.text(r'$50.00'), findsOneWidget); // Raw, though others exist.
    await tester.tap(find.text('Ken Griffey Jr.'));
    await tester.pumpAndSettle();
    // The typical price, and the newest row in the history.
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

  testWidgets('the keyboard closes on a tap or scroll outside the box', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(overrides: fakeBackend(), child: const SluggrApp()),
    );
    await openSearch(tester);
    final box = find.byType(TextField);
    bool keyboard() => tester.testTextInput.isVisible;

    // Without typing anything.
    await tester.tap(box);
    await tester.pump();
    expect(keyboard(), isTrue);
    await tester.tap(find.textContaining('Search for a card'));
    await tester.pump();
    expect(keyboard(), isFalse);

    // The clear button is part of the box, so typing can go on.
    await tester.enterText(box, 'griffey');
    await tester.pump();
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump();
    expect(keyboard(), isTrue);

    // What was typed stays when the results are scrolled.
    await search(tester, 'griffey');
    await tester.tap(box);
    await tester.pump();
    expect(keyboard(), isTrue);
    await tester.drag(find.text('1 card for “griffey”'), const Offset(0, -50));
    await tester.pumpAndSettle();
    expect(keyboard(), isFalse);
    expect(find.widgetWithText(TextField, 'griffey'), findsOneWidget);

    // One tap both closes the keyboard and opens the card.
    await tester.tap(box);
    await tester.pump();
    await tester.tap(find.text('Ken Griffey Jr.'));
    await tester.pumpAndSettle();
    expect(keyboard(), isFalse);
    expect(find.text('Sample Raw listing 1'), findsOneWidget);
  });

  testWidgets('says when nothing matches', (tester) async {
    await tester.pumpWidget(
      ProviderScope(overrides: fakeBackend(), child: const SluggrApp()),
    );
    await search(tester, 'zzz');
    expect(find.textContaining('No cards match “zzz”.'), findsOneWidget);
  });

  testWidgets('says when cards only come close', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: fakeBackend(
          catalog: _SignInCatalog(),
          auth: FakeAuthService(signedIn: FakeAuthService.user),
        ),
        child: const SluggrApp(),
      ),
    );
    await search(tester, 'grifey');
    expect(
      find.text('No exact match for “grifey”. These come close.'),
      findsOneWidget,
    );
    expect(find.text('Ken Griffey Jr.'), findsOneWidget);
  });

  testWidgets('says when a card has no prices', (tester) async {
    await tester.pumpWidget(
      ProviderScope(overrides: fakeBackend(), child: const SluggrApp()),
    );
    await search(tester, 'mantle');
    expect(find.text('Checking price…'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('No price yet'), findsOneWidget);
    await tester.tap(find.text('Mickey Mantle'));
    await tester.pumpAndSettle();
    expect(find.text('No prices for this card yet.'), findsOneWidget);
  });

  testWidgets('says when a linked card does not exist', (tester) async {
    final container = ProviderContainer(overrides: fakeBackend());
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const SluggrApp()),
    );
    container.read(routerProvider).go('/cards/nope');
    await tester.pumpAndSettle();
    expect(find.text('This card isn’t in the catalog.'), findsOneWidget);
  });

  testWidgets('says when prices fail to load', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (count, error) => null,
        overrides: fakeBackend(pricing: _BrokenPricing()),
        child: const SluggrApp(),
      ),
    );
    await search(tester, 'griffey');
    await tester.tap(find.text('Ken Griffey Jr.'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Prices aren’t loading'), findsOneWidget);
  });

  testWidgets('searches only once the query is submitted', (tester) async {
    final catalog = _SignInCatalog();
    await tester.pumpWidget(
      ProviderScope(
        overrides: fakeBackend(
          catalog: catalog,
          auth: FakeAuthService(signedIn: FakeAuthService.user),
        ),
        child: const SluggrApp(),
      ),
    );
    await openSearch(tester);
    await tester.enterText(find.byType(TextField), 'griffey');
    await tester.pumpAndSettle();
    expect(catalog.searches, 0);
    expect(find.text('Ken Griffey Jr.'), findsNothing);

    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(catalog.searches, 1);
    expect(find.text('Ken Griffey Jr.'), findsOneWidget);
  });

  testWidgets('asks signed-out users to sign in to search', (tester) async {
    final catalog = _SignInCatalog();
    await tester.pumpWidget(
      ProviderScope(
        overrides: fakeBackend(catalog: catalog),
        child: const SluggrApp(),
      ),
    );
    await search(tester, 'griffey');
    expect(find.text('Sign in to search for cards.'), findsOneWidget);
    expect(catalog.searches, 0);

    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to save cards to your collections.'), findsOne);
  });

  testWidgets('submitting the same search again retries it', (tester) async {
    final catalog = _SignInCatalog()..failures = 1;
    await tester.pumpWidget(
      ProviderScope(
        retry: (count, error) => null,
        overrides: fakeBackend(
          catalog: catalog,
          auth: FakeAuthService(signedIn: FakeAuthService.user),
        ),
        child: const SluggrApp(),
      ),
    );
    await search(tester, 'griffey');
    expect(find.textContaining('Search isn’t working'), findsOneWidget);

    // Submitting moves focus off the box, so go back to it first.
    await tester.tap(find.byType(TextField));
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(catalog.searches, 2);
    expect(find.text('Ken Griffey Jr.'), findsOneWidget);
  });

  testWidgets('the clear button shows while there is text, and resets', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(overrides: fakeBackend(), child: const SluggrApp()),
    );
    await openSearch(tester);
    final clear = find.byTooltip('Clear search');
    expect(clear, findsNothing);

    await tester.enterText(find.byType(TextField), 'g');
    await tester.pumpAndSettle();
    expect(clear, findsOneWidget);

    await search(tester, 'griffey');
    expect(find.text('Ken Griffey Jr.'), findsOneWidget);

    await tester.tap(clear);
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);
    expect(field.focusNode!.hasFocus, isTrue);
    expect(find.text('Ken Griffey Jr.'), findsNothing);
    expect(clear, findsNothing);
  });
}
