import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sluggr/data/recent_searches.dart';
import 'package:sluggr/data/theme_setting.dart';
import 'package:sluggr/main.dart';
import 'package:sluggr/router.dart';

import '../fakes.dart';

void main() {
  late SharedPreferences preferences;

  Future<ProviderContainer> start(
    WidgetTester tester, {
    List<String> saved = const [],
    String path = '/search',
  }) async {
    SharedPreferences.setMockInitialValues({'recent_searches': saved});
    preferences = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        ...fakeBackend(),
        preferencesProvider.overrideWithValue(preferences),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const SluggrApp()),
    );
    container.read(routerProvider).go(path);
    await tester.pumpAndSettle();
    return container;
  }

  List<String>? stored() => preferences.getStringList('recent_searches');

  /// Lets price lookups for the cards found finish.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
  }

  testWidgets('remembers searches and repeats them', (tester) async {
    await start(tester);
    expect(find.text('Recent searches'), findsNothing);
    expect(find.textContaining('Search for a card'), findsOneWidget);

    for (final query in ['mantle', ' griffey ', '   ']) {
      await tester.enterText(find.byType(TextField), query);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);
    }
    expect(stored(), ['griffey', 'mantle']);
    expect(find.text('Recent searches'), findsOneWidget);

    await tester.tap(find.text('mantle'));
    await settle(tester);
    expect(find.text('Mickey Mantle'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(stored(), ['mantle', 'griffey']);
    // Back to the list, with the last search first.
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('mantle')).dy,
      lessThan(tester.getTopLeft(find.text('griffey')).dy),
    );
  });

  testWidgets('remembers searches started elsewhere', (tester) async {
    await start(tester, path: '/search?q=griffey');
    await settle(tester);
    expect(stored(), ['griffey']);
  });

  testWidgets('removes one search', (tester) async {
    await start(tester, saved: ['mantle', 'griffey']);
    await tester.tap(find.byTooltip('Remove “mantle”'));
    await tester.pumpAndSettle();
    expect(find.text('mantle'), findsNothing);
    expect(find.text('griffey'), findsOneWidget);
    expect(stored(), ['griffey']);
    await tester.tap(find.byTooltip('Remove “griffey”'));
    await tester.pumpAndSettle();
    expect(find.text('Recent searches'), findsNothing);
  });

  testWidgets('clears every search after confirming', (tester) async {
    await start(tester, saved: ['mantle', 'griffey']);
    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(stored(), ['mantle', 'griffey']);
    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Clear all'));
    await tester.pumpAndSettle();
    expect(stored(), isEmpty);
    expect(find.textContaining('Search for a card'), findsOneWidget);
  });

  testWidgets('keeps the newest ten, each once', (tester) async {
    final container = await start(tester);
    final searches = container.read(recentSearchesProvider.notifier);
    for (var i = 1; i <= 12; i++) {
      searches.add('card $i');
    }
    searches.add('CARD 5');
    expect(stored(), hasLength(10));
    expect(stored()!.take(3), ['CARD 5', 'card 12', 'card 11']);
    expect(stored(), isNot(contains('card 5')));
  });
}
