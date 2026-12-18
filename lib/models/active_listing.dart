import 'grade.dart';

/// A card currently for sale. Fetched live, so it has no database table.
class ActiveListing {
  const ActiveListing({
    required this.title,
    required this.grade,
    required this.priceCents,
    this.url,
  });

  /// From the ebay-listings Edge Function.
  factory ActiveListing.fromJson(Map<String, dynamic> json) => ActiveListing(
    title: json['title'] as String,
    grade: Grade.fromKey(json['grade'] as String),
    priceCents: json['price_cents'] as int,
    url: json['url'] as String?,
  );

  final String title;
  final Grade grade;

  /// US cents, without shipping.
  final int priceCents;

  /// The listing's page, if it has one.
  final String? url;
}
