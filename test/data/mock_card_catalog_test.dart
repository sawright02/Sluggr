import 'package:card_price_app/data/mock_card_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:card_price_app/data/sample_cards.dart';

void main() {
  Future<List<String>> search(String query) async => [
    for (final entry in await const MockCardCatalog().search(query))
      entry.card.id,
  ];

  test('matches words in any order, ignoring case and accents', () async {
    expect(await search('TROUT 2011'), [
      SampleCards.trout2011,
      SampleCards.trout2011Gold,
    ]);
    expect(await search('gold trout'), [SampleCards.trout2011Gold]);
    expect(await search('us250'), [SampleCards.acuna2018]);
    expect(await search('acuna'), [SampleCards.acuna2018]);
  });

  test('returns nothing for blank or unmatched queries', () async {
    expect(await search('  '), isEmpty);
    expect(await search('trout 1952'), isEmpty);
  });
}
