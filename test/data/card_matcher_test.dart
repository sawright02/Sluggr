import 'package:card_price_app/data/mock_card_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<List<String>> identify(String text) async => [
    for (final entry in await const MockCardCatalog().identify(text))
      entry.card.id,
  ];

  test('finds the player from a card front', () async {
    expect(await identify('SEATTLE\nKEN GRIFFEY JR.\nOF'), ['griffey-1989']);
    expect(await identify('BRAVES\nRONALD ACUÑA JR.'), ['acuna-2018']);
  });

  test('puts the base card first unless the variant is named', () async {
    expect(await identify('MIKE TROUT'), ['trout-2011', 'trout-2011-gold']);
    expect(await identify('MIKE TROUT\nGOLD'), [
      'trout-2011-gold',
      'trout-2011',
    ]);
  });

  test('tolerates common misreadings', () async {
    expect(await identify('MICKEY MANTIE'), ['mantle-1952']);
    expect(await identify('DEREKJETER'), ['jeter-1993']);
    expect((await identify('U5175')).first, 'trout-2011');
  });

  test('a distinctive number is enough, a plain one is not', () async {
    expect(await identify('#US250'), ['acuna-2018']);
    expect(await identify('HITS 279 HR 311 AVG 1 1993 SP'), isEmpty);
  });

  test('the number outranks the name alone', () async {
    // A back that mentions another player.
    final ids = await identify(
      'US250 RONALD ACUNA JR. 2018 TOPPS UPDATE compared to Mike Trout',
    );
    expect(ids.first, 'acuna-2018');
  });

  test('ignores shared first names and unrelated text', () async {
    expect(await identify('MIKE PIAZZA'), isEmpty);
    expect(await identify('TOPPS UPDATE 2011'), isEmpty);
    expect(await identify(''), isEmpty);
  });
}
