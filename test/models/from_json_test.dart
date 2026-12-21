import 'package:sluggr/models/active_listing.dart';
import 'package:sluggr/models/card_set.dart';
import 'package:sluggr/models/collection.dart';
import 'package:sluggr/models/grade.dart';
import 'package:sluggr/models/price_point.dart';
import 'package:sluggr/models/sport.dart';
import 'package:sluggr/models/trading_card.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Sport', () {
    final sport = Sport.fromJson({'id': 's1', 'name': 'Baseball'});
    expect((sport.id, sport.name), ('s1', 'Baseball'));
  });

  test('CardSet', () {
    final set = CardSet.fromJson({
      'id': 'set1',
      'sport_id': 's1',
      'name': 'Topps Update',
    });
    expect((set.id, set.sportId, set.name), ('set1', 's1', 'Topps Update'));
  });

  test('TradingCard, with and without a variant', () {
    final row = {
      'id': 'c1',
      'set_id': 'set1',
      'player': 'Example Player',
      'year': 2011,
      'number': 'US175',
      'variant': null,
    };
    final base = TradingCard.fromJson(row);
    expect(
      (base.id, base.setId, base.player, base.year, base.number, base.variant),
      ('c1', 'set1', 'Example Player', 2011, 'US175', null),
    );
    expect(base.imageUrl, isNull);
    final gold = TradingCard.fromJson({
      ...row,
      'variant': 'Gold',
      'image_url': 'https://i.ebayimg.com/images/g/abc/s-l225.jpg',
    });
    expect(gold.variant, 'Gold');
    expect(gold.imageUrl, 'https://i.ebayimg.com/images/g/abc/s-l225.jpg');
  });

  test('PricePoint', () {
    final point = PricePoint.fromJson({
      'id': 'p1',
      'card_id': 'c1',
      'source': 'pricecharting',
      'grade': 'psa-10',
      'price_cents': 123456,
      'date': '2026-12-01',
    });
    expect(
      (point.id, point.cardId, point.source, point.priceCents, point.date),
      ('p1', 'c1', 'pricecharting', 123456, DateTime(2026, 12)),
    );
    expect(point.grade, Grade.graded(Grader.psa, 10));
  });

  test('Collection', () {
    final collection = Collection.fromJson({
      'id': 'col1',
      'user_id': 'u1',
      'name': 'Rookies',
    });
    expect(
      (collection.id, collection.userId, collection.name),
      ('col1', 'u1', 'Rookies'),
    );
  });

  test('CollectionItem', () {
    final item = CollectionItem.fromJson({
      'id': 'i1',
      'collection_id': 'col1',
      'card_id': 'c1',
      'grade': 'raw',
      'quantity': 2,
    });
    expect(
      (item.id, item.collectionId, item.cardId, item.grade, item.quantity),
      ('i1', 'col1', 'c1', Grade.raw, 2),
    );
  });

  test('ActiveListing, as the ebay-listings function sends it', () {
    final listing = ActiveListing.fromJson({
      'title': '1989 Upper Deck Ken Griffey Jr. #1 BGS 9.5',
      'grade': 'bgs-9.5',
      'price_cents': 45000,
      'url': 'https://www.ebay.com/itm/1',
      'image_url': null,
    });
    expect(listing.grade, Grade.graded(Grader.bgs, 9.5));
    expect(listing.priceCents, 45000);
    expect(listing.url, 'https://www.ebay.com/itm/1');
  });
}
