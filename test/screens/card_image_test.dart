import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sluggr/screens/card_image.dart';

void main() {
  const ebay = 'https://i.ebayimg.com/images/g/abc/s-l1600.jpg';

  test('asks eBay for the smallest size that is sharp enough', () {
    expect(sizedImageUrl(ebay, 80), endsWith('/s-l140.jpg'));
    expect(sizedImageUrl(ebay, 120), endsWith('/s-l225.jpg'));
    expect(sizedImageUrl(ebay, 360), endsWith('/s-l960.jpg'));
    expect(sizedImageUrl(ebay, 2000), endsWith('/s-l1600.jpg'));
    const other = 'https://i.ebayimg.com/00/s/abc/1.JPG';
    expect(sizedImageUrl(other, 80), other);
  });

  testWidgets('shows a placeholder without a photo or when it won’t load', (
    tester,
  ) async {
    Future<void> show(String? url) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(child: CardImage(url: url, width: 40)),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(null);
    expect(find.byIcon(Icons.image_outlined), findsOneWidget);
    // Tests answer every image request with an error.
    await show(ebay);
    expect(find.byIcon(Icons.image_outlined), findsOneWidget);
  });
}
