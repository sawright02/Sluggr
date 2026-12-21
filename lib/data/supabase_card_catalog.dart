import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../models/card_set.dart';
import '../models/trading_card.dart';
import 'card_catalog.dart';
import 'card_matcher.dart';

/// The catalog in Supabase. Searching goes through the card-search Edge
/// Function, which adds cards from eBay listings; reading cards goes straight
/// to the tables, which anyone may read.
class SupabaseCardCatalog implements CardCatalog {
  const SupabaseCardCatalog(this._client);

  final supabase.SupabaseClient _client;

  /// Identifying a photo ranks at most this many catalog cards.
  static const _identifyLimit = 2000;

  static const _columns =
      'id, set_id, player, year, number, variant, image_url, '
      'card_sets(id, sport_id, name)';

  /// The function checks for a signed-in user, to protect eBay's call limit.
  @override
  bool get searchNeedsSignIn => true;

  @override
  Future<List<CatalogEntry>> search(String query) async {
    if (query.trim().length < 3) return const [];
    final response = await _client.functions.invoke(
      'card-search',
      body: {'query': query},
    );
    final body = response.data as Map<String, dynamic>;
    return [
      for (final entry in body['cards'] as List)
        CatalogEntry(
          card: TradingCard.fromJson(
            (entry as Map<String, dynamic>)['card'] as Map<String, dynamic>,
          ),
          set: CardSet.fromJson(entry['set'] as Map<String, dynamic>),
        ),
    ];
  }

  /// Ranks cards already in the catalog. Use `searchFromPhoto` for a card
  /// nobody has searched for yet.
  @override
  Future<List<CatalogEntry>> identify(String photoText) async {
    final rows = await _client
        .from('cards')
        .select(_columns)
        .limit(_identifyLimit);
    return rankMatches(photoText, rows.map(_entry));
  }

  @override
  Future<CatalogEntry?> find(String cardId) async {
    final row = await _client
        .from('cards')
        .select(_columns)
        .eq('id', cardId)
        .maybeSingle();
    return row == null ? null : _entry(row);
  }

  static CatalogEntry _entry(Map<String, dynamic> row) => CatalogEntry(
    card: TradingCard.fromJson(row),
    set: CardSet.fromJson(row['card_sets'] as Map<String, dynamic>),
  );
}
