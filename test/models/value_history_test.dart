import 'package:flutter_test/flutter_test.dart';
import 'package:sluggr/models/asking_price.dart';
import 'package:sluggr/models/grade.dart';
import 'package:sluggr/models/value_history.dart';

void main() {
  DateTime day(int day) => DateTime.utc(2026, 12, day);
  List<AskingPrice> prices(Map<int, int> centsByDay) => [
    for (final MapEntry(:key, :value) in centsByDay.entries)
      AskingPrice(
        cardId: 'card',
        grade: Grade.raw,
        priceCents: value,
        listings: 5,
        date: day(key),
      ),
  ];

  test('adds up copies, and carries prices over days without one', () {
    expect(
      valueHistory([
        (quantity: 2, prices: prices({22: 300, 20: 100})),
        (quantity: 1, prices: prices({21: 50, 20: 10})),
      ]),
      [
        (date: day(22), cents: 650),
        (date: day(21), cents: 250),
        (date: day(20), cents: 210),
      ],
    );
  });

  test('starts once every card has a price', () {
    expect(
      valueHistory([
        (quantity: 1, prices: prices({22: 300, 21: 200, 19: 100})),
        (quantity: 1, prices: prices({22: 5, 20: 1})),
      ]),
      [
        (date: day(22), cents: 305),
        (date: day(21), cents: 201),
        // The first card was last priced the day before.
        (date: day(20), cents: 101),
      ],
    );
  });

  test('is empty without cards', () => expect(valueHistory([]), isEmpty));
}
