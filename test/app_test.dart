import 'package:card_price_app/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('app starts on the home screen', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: CardPriceApp()));
    await tester.pumpAndSettle();
    expect(find.text('Card Price App'), findsOneWidget);
  });
}
