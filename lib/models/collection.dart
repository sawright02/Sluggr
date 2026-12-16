import 'grade.dart';

class Collection {
  const Collection({
    required this.id,
    required this.userId,
    required this.name,
  });

  factory Collection.fromJson(Map<String, dynamic> json) => Collection(
    id: json['id'] as String,
    userId: json['user_id'] as String,
    name: json['name'] as String,
  );

  final String id;
  final String userId;
  final String name;
}

/// Copies of one card at one grade within a collection.
class CollectionItem {
  const CollectionItem({
    required this.id,
    required this.collectionId,
    required this.cardId,
    required this.grade,
    required this.quantity,
  });

  factory CollectionItem.fromJson(Map<String, dynamic> json) => CollectionItem(
    id: json['id'] as String,
    collectionId: json['collection_id'] as String,
    cardId: json['card_id'] as String,
    grade: Grade.fromKey(json['grade'] as String),
    quantity: json['quantity'] as int,
  );

  final String id;
  final String collectionId;
  final String cardId;
  final Grade grade;
  final int quantity;
}
