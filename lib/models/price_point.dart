import 'grade.dart';

/// One entry in a card's sold-price history at a given grade.
class PricePoint {
  const PricePoint({
    required this.id,
    required this.cardId,
    required this.source,
    required this.grade,
    required this.priceCents,
    required this.date,
  });

  factory PricePoint.fromJson(Map<String, dynamic> json) => PricePoint(
    id: json['id'] as String,
    cardId: json['card_id'] as String,
    source: json['source'] as String,
    grade: Grade.fromKey(json['grade'] as String),
    priceCents: json['price_cents'] as int,
    date: DateTime.parse(json['date'] as String),
  );

  final String id;
  final String cardId;

  /// The pricing provider, such as `pricecharting`.
  final String source;
  final Grade grade;

  /// US cents.
  final int priceCents;

  /// A calendar date; the time part is always midnight.
  final DateTime date;
}
