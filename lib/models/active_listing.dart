import 'grade.dart';

/// A card currently for sale. Fetched live, so it has no database table.
class ActiveListing {
  const ActiveListing({
    required this.title,
    required this.grade,
    required this.priceCents,
  });

  final String title;
  final Grade grade;

  /// US cents.
  final int priceCents;
}
