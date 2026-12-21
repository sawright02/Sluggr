/// A card in the catalog. Not named `Card`, to avoid clashing with the
/// Material widget.
class TradingCard {
  const TradingCard({
    required this.id,
    required this.setId,
    required this.player,
    required this.year,
    required this.number,
    this.variant,
    this.imageUrl,
  });

  factory TradingCard.fromJson(Map<String, dynamic> json) => TradingCard(
    id: json['id'] as String,
    setId: json['set_id'] as String,
    player: json['player'] as String,
    year: json['year'] as int,
    number: json['number'] as String,
    variant: json['variant'] as String?,
    imageUrl: json['image_url'] as String?,
  );

  final String id;
  final String setId;
  final String player;
  final int year;

  /// Text, because numbers such as `US250` and `T87-1` are common.
  final String number;

  /// The parallel or variation, or null for the base card.
  final String? variant;

  /// A photo from one of its eBay listings, if it has had any.
  final String? imageUrl;
}
