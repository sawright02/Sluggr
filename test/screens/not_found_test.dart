import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sluggr/main.dart';
import 'package:sluggr/router.dart';

import '../fakes.dart';

void main() {
  testWidgets('an address that leads nowhere offers the way home', (
    tester,
  ) async {
    final container = ProviderContainer(overrides: fakeBackend());
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const SluggrApp()),
    );
    container.read(routerProvider).go('/nowhere');
    await tester.pumpAndSettle();
    expect(find.text('There’s no page at this address.'), findsOneWidget);
    expect(find.textContaining('Exception'), findsNothing);

    await tester.tap(find.text('Go to home'));
    await tester.pumpAndSettle();
    expect(find.text('What’s your card worth?'), findsOneWidget);
  });
}
