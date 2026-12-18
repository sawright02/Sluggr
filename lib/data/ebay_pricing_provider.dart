import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../models/active_listing.dart';
import '../models/price_point.dart';
import 'pricing_provider.dart';

/// Live eBay listings, through the ebay-listings Edge Function, with sold
/// history from [sales] until there is a real source for it.
class EbayPricingProvider implements PricingProvider {
  const EbayPricingProvider(this._functions, {required this.sales});

  final supabase.FunctionsClient _functions;
  final PricingProvider sales;

  /// The function checks for a signed-in user, to protect eBay's call limit.
  @override
  bool get listingsNeedSignIn => true;

  @override
  Future<List<ActiveListing>> activeListings(String cardId) async {
    final response = await _functions.invoke(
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
  Future<List<PricePoint>> soldHistory(String cardId) =>
      sales.soldHistory(cardId);
}
