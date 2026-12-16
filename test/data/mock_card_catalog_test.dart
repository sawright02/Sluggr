import 'package:card_price_app/data/mock_card_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<List<String>> search(String query) async => [
    for (final entry in await const MockCardCatalog().search(query))
      entry.card.id,
  ];

  test('matches words in any order, ignoring case and accents', () async {
    expect(await search('TROUT 2011'), ['trout-2011', 'trout-2011-gold']);
    expect(await search('gold trout'), ['trout-2011-gold']);
    expect(await search('us250'), ['acuna-2018']);
    expect(await search('acuna'), ['acuna-2018']);
  });

  test('returns nothing for blank or unmatched queries', () async {
    expect(await search('  '), isEmpty);
    expect(await search('trout 1952'), isEmpty);
  });
}
