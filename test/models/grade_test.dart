import 'package:card_price_app/models/grade.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('keys round-trip and have readable labels', () {
    const labels = {
      'raw': 'Raw',
      'psa-10': 'PSA 10',
      'psa-9': 'PSA 9',
      'bgs-9.5': 'BGS 9.5',
    };
    labels.forEach((key, label) {
      final grade = Grade.fromKey(key);
      expect(grade.key, key);
      expect(grade.label, label);
    });
  });

  test('equal grades are interchangeable as map keys', () {
    final prices = {Grade.graded(Grader.psa, 10): 100, Grade.raw: 5};
    expect(prices[Grade.fromKey('psa-10')], 100);
    expect(prices[Grade.fromKey('raw')], 5);
    expect(prices[Grade.fromKey('sgc-10')], isNull);
  });

  test('rejects malformed keys', () {
    for (final key in [
      '', 'PSA 10', 'psa', 'psa-0', 'psa-11', 'psa-10.5', 'psa-9.5', //
      'bgs-9.2', 'abc-9', 'raw-9',
    ]) {
      expect(() => Grade.fromKey(key), throwsFormatException, reason: key);
    }
  });

  test('rejects scores that are not awarded', () {
    for (final score in [0.5, 10.5, 9.2, 9.5, double.nan]) {
      expect(() => Grade.graded(Grader.psa, score), throwsArgumentError);
    }
  });
}
