import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../models/active_listing.dart';
import '../models/card_price.dart';
import 'pricing_provider.dart';

/// Live eBay listings, through the ebay-listings Edge Function, and the
/// typical asking prices it saves each time it looks a card up. Sold prices are
/// saved daily by the sold-prices Edge Function.
class EbayPricingProvider implements PricingProvider {
  const EbayPricingProvider(this._client);

  final supabase.SupabaseClient _client;

  /// The function checks for a signed-in user, to protect eBay's call limit.
  @override
  bool get listingsNeedSignIn => true;

  @override
  Future<List<ActiveListing>> activeListings(String cardId) async {
    final response = await _client.functions.invoke(
      'ebay-listings',
      body: {'card_id': cardId},
    );
    final body = response.data as Map<String, dynamic>;
    return [
      for (final listing in body['listings'] as List)
        ActiveListing.fromJson(listing as Map<String, dynamic>),
    ];
  }

  @override
  Future<List<AskingPrice>> askingPrices(String cardId) async {
    final rows = await _client
        .from('asking_prices')
        .select('card_id, grade, price_cents, listings, date')
        .eq('card_id', cardId)
        .order('date', ascending: false);
    return rows.map(AskingPrice.fromJson).toList();
  }

  @override
  Future<List<SoldPrice>> soldPrices(String cardId) async {
    final rows = await _client
        .from('sold_prices')
        .select('card_id, grade, price_cents, sales, since, date')
        .eq('card_id', cardId)
        .order('date', ascending: false);
    return rows.map(SoldPrice.fromJson).toList();
  }
}
