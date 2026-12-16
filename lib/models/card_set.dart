/// A card release, such as Topps Chrome. Not named `Set`, to avoid clashing
/// with `dart:core`.
class CardSet {
  const CardSet({required this.id, required this.sportId, required this.name});

  factory CardSet.fromJson(Map<String, dynamic> json) => CardSet(
    id: json['id'] as String,
    sportId: json['sport_id'] as String,
    name: json['name'] as String,
  );

  final String id;
  final String sportId;
  final String name;
}
