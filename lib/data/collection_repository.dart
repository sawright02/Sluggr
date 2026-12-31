import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../models/collection.dart';
import '../models/grade.dart';

/// A collection with everything in it.
class CollectionContents {
  const CollectionContents({required this.collection, required this.items});

  final Collection collection;
  final List<CollectionItem> items;
}

/// The signed-in user's collections.
abstract interface class CollectionRepository {
  /// Sorted by name.
  Future<List<CollectionContents>> collections();

  Future<Collection> createCollection(String name);

  Future<void> renameCollection(String collectionId, String name);

  Future<void> deleteCollection(String collectionId);

  /// Adds [quantity] copies, on top of any already there at that grade.
  Future<void> addCard({
    required String collectionId,
    required String cardId,
    required Grade grade,
    required int quantity,
  });

  /// [quantity] must be at least 1. Use [removeItem] to remove.
  Future<void> setQuantity(String itemId, int quantity);

  Future<void> removeItem(String itemId);
}

class SupabaseCollectionRepository implements CollectionRepository {
  const SupabaseCollectionRepository(this._db);

  final supabase.SupabaseClient _db;

  @override
  Future<List<CollectionContents>> collections() async {
    // Row-level security limits this to the signed-in user's collections.
    final rows = await _db
        .from('collections')
        .select('id, user_id, name, collection_items(*)')
        .order('name', ascending: true); // Descending by default.
    return [
      for (final row in rows)
        CollectionContents(
          collection: Collection.fromJson(row),
          items: [
            for (final item in row['collection_items'] as List)
              CollectionItem.fromJson(item as Map<String, dynamic>),
          ],
        ),
    ];
  }

  @override
  Future<Collection> createCollection(String name) async {
    // user_id defaults to the signed-in user.
    final row = await _db
        .from('collections')
        .insert({'name': name})
        .select()
        .single();
    return Collection.fromJson(row);
  }

  @override
  Future<void> renameCollection(String collectionId, String name) =>
      _db.from('collections').update({'name': name}).eq('id', collectionId);

  @override
  Future<void> deleteCollection(String collectionId) =>
      _db.from('collections').delete().eq('id', collectionId);

  @override
  Future<void> addCard({
    required String collectionId,
    required String cardId,
    required Grade grade,
    required int quantity,
  }) async {
    final existing = await _db
        .from('collection_items')
        .select('id, quantity')
        .eq('collection_id', collectionId)
        .eq('card_id', cardId)
        .eq('grade', grade.key)
        .maybeSingle();
    if (existing == null) {
      await _db.from('collection_items').insert({
        'collection_id': collectionId,
        'card_id': cardId,
        'grade': grade.key,
        'quantity': quantity,
      });
    } else {
      await setQuantity(
        existing['id'] as String,
        (existing['quantity'] as int) + quantity,
      );
    }
  }

  @override
  Future<void> setQuantity(String itemId, int quantity) => _db
      .from('collection_items')
      .update({'quantity': quantity})
      .eq('id', itemId);

  @override
  Future<void> removeItem(String itemId) =>
      _db.from('collection_items').delete().eq('id', itemId);
}
