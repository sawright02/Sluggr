import '../models/active_listing.dart';
import '../models/card_price.dart';

/// Where prices come from. Screens depend only on this, so sources can be
/// swapped or combined without changing them.
abstract interface class PricingProvider {
  /// Whether [activeListings] works only for a signed-in user.
  bool get listingsNeedSignIn;

  /// Cards for sale now, at every grade.
  Future<List<ActiveListing>> activeListings(String cardId);

  /// Typical asking prices saved so far at every grade, newest first. Fetching
  /// [activeListings] saves the current day's.
  Future<List<AskingPrice>> askingPrices(String cardId);

  /// Typical sold prices saved so far, newest first. Only cards in someone's
  /// collection have any, at the grades owned.
  Future<List<SoldPrice>> soldPrices(String cardId);
}
