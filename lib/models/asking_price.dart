import 'grade.dart';

/// What a card at a grade typically listed for on one day. An asking price,
/// not a sale: cards usually sell for less.
class AskingPrice {
  const AskingPrice({
    required this.cardId,
    required this.grade,
    required this.priceCents,
    required this.listings,
    required this.date,
  });

  factory AskingPrice.fromJson(Map<String, dynamic> json) => AskingPrice(
    cardId: json['card_id'] as String,
    grade: Grade.fromKey(json['grade'] as String),
    priceCents: json['price_cents'] as int,
    listings: json['listings'] as int,
    date: DateTime.parse(json['date'] as String),
  );

  final String cardId;
  final Grade grade;

  /// The median, in US cents, without shipping.
  final int priceCents;

  /// How many listings [priceCents] is based on.
  final int listings;

  /// Whether too few listings back this price to call it typical: one or two
  /// sellers may be asking far more or less than most would.
  bool get isRough => listings < 3;

  /// A calendar date in UTC; the time part is always midnight.
  final DateTime date;
}
