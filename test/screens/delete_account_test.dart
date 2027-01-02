import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sluggr/data/recent_searches.dart';
import 'package:sluggr/main.dart';
import 'package:sluggr/router.dart';

import '../fakes.dart';

void main() {
  late FakeAuthService auth;
  late ProviderContainer container;

  final confirm = find.widgetWithText(FilledButton, 'Delete account');

  Future<void> openDialog(WidgetTester tester) async {
    auth = FakeAuthService();
    await auth.signUp(email: 'fan@example.com', password: 'longenough');
    container = ProviderContainer(
      retry: (count, error) => null,
      overrides: fakeBackend(
        auth: auth,
        collections: FakeCollectionRepository(),
      ),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const SluggrApp()),
    );
    container.read(routerProvider).go('/collections');
    await tester.pumpAndSettle();
    container.read(recentSearchesProvider.notifier).add('trout 2011');
    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    expect(find.textContaining('fan@example.com'), findsOne);
  }

  Future<void> submit(WidgetTester tester, String password) async {
    await tester.enterText(find.byType(TextField), password);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
  }

  testWidgets('deletes the account, then shows home signed out', (
    tester,
  ) async {
    await openDialog(tester);
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);

    await submit(tester, 'longenough');

    expect(find.text('Your account was deleted.'), findsOne);
    expect(find.text('What’s your card worth?'), findsOne);
    expect(auth.currentUser, isNull);
    expect(container.read(recentSearchesProvider), isEmpty);
    await expectLater(
      auth.signIn(email: 'fan@example.com', password: 'longenough'),
      throwsException,
    );
  });

  testWidgets('a wrong password or a failure keeps the account', (
    tester,
  ) async {
    await openDialog(tester);

    await submit(tester, 'wrong');
    expect(find.text('That password isn’t right.'), findsOne);

    auth.deletionBroken = true;
    await submit(tester, 'longenough');
    expect(find.text('Couldn’t reach the server.'), findsOne);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('My collections'), findsOne);
    expect(auth.currentUser, isNotNull);
    expect(container.read(recentSearchesProvider), ['trout 2011']);
  });
}
