import '../models/active_listing.dart';
import '../models/price_point.dart';

/// Where prices come from. Screens depend only on this, so sources can be
/// swapped or combined without changing them.
abstract interface class PricingProvider {
  /// Cards for sale now, at every grade.
  Future<List<ActiveListing>> activeListings(String cardId);

  /// Past sales at every grade, newest first.
  Future<List<PricePoint>> soldHistory(String cardId);
}
