import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sluggr/screens/page_body.dart';

void main() {
  testWidgets('a message scrolls when large text leaves too little room', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 200,
            height: 100,
            child: PageMessage('A long message. ' * 20),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
