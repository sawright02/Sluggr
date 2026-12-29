import 'grade.dart';

/// What a card at a grade typically goes for, worked out on one day.
sealed class CardPrice {
  const CardPrice({
    required this.cardId,
    required this.grade,
    required this.priceCents,
    required this.date,
  });

  final String cardId;
  final Grade grade;

  /// The median, in US cents, without shipping.
  final int priceCents;

  /// A calendar date in UTC; the time part is always midnight.
  final DateTime date;

  /// How many sales or listings [priceCents] is based on.
  int get count;

  /// [count] in words, such as "3 sales".
  String get countLabel;

  /// Whether too few sales or listings back this price to call it typical: one
  /// or two may be far higher or lower than most would.
  bool get isRough => count < 3;
}

/// What a card typically listed for. Cards usually sell for less.
class AskingPrice extends CardPrice {
  const AskingPrice({
    required super.cardId,
    required super.grade,
    required super.priceCents,
    required this.listings,
    required super.date,
  });

  factory AskingPrice.fromJson(Map<String, dynamic> json) => AskingPrice(
    cardId: json['card_id'] as String,
    grade: Grade.fromKey(json['grade'] as String),
    priceCents: json['price_cents'] as int,
    listings: json['listings'] as int,
    date: DateTime.parse(json['date'] as String),
  );

  final int listings;

  @override
  int get count => listings;

  @override
  String get countLabel =>
      listings == 1 ? '1 eBay listing' : '$listings eBay listings';
}

/// What a card typically sold for, from its latest sales.
class SoldPrice extends CardPrice {
  const SoldPrice({
    required super.cardId,
    required super.grade,
    required super.priceCents,
    required this.sales,
    required this.since,
    required super.date,
  });

  factory SoldPrice.fromJson(Map<String, dynamic> json) => SoldPrice(
    cardId: json['card_id'] as String,
    grade: Grade.fromKey(json['grade'] as String),
    priceCents: json['price_cents'] as int,
    sales: json['sales'] as int,
    since: DateTime.parse(json['since'] as String),
    date: DateTime.parse(json['date'] as String),
  );

  final int sales;

  /// The date of the oldest sale it is based on.
  final DateTime since;

  @override
  int get count => sales;

  @override
  String get countLabel => sales == 1 ? '1 sale' : '$sales sales';

  /// Whether it is from older sales, the card having had none in the 90 days
  /// before it was worked out. Keep in step with the sold-prices function.
  bool get isFromOlderSales =>
      DateTime.utc(
        date.year,
        date.month,
        date.day,
      ).difference(DateTime.utc(since.year, since.month, since.day)).inDays >
      90;

  /// Whether it is recent enough to go by. One is saved every day a card has
  /// sales from the last six months, so an old one means it stopped selling, or
  /// that sold prices stopped coming.
  bool isCurrent(DateTime now) => now.toUtc().difference(date).inDays <= 14;
}
