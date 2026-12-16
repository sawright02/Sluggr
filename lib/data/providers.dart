import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/active_listing.dart';
import '../models/price_point.dart';
import 'card_catalog.dart';
import 'card_photo_reader.dart';
import 'mock_card_catalog.dart';
import 'mock_pricing_provider.dart';
import 'pricing_provider.dart';

// Swap these two for real sources.
final cardCatalogProvider = Provider<CardCatalog>(
  (ref) => const MockCardCatalog(),
);
final pricingProvider = Provider<PricingProvider>(
  (ref) => const MockPricingProvider(),
);

final cardPhotoReaderProvider = Provider<CardPhotoReader>(
  (ref) => const DeviceCardPhotoReader(),
);

final cardSearchProvider = FutureProvider.autoDispose
    .family<List<CatalogEntry>, String>(
      (ref, query) => ref.watch(cardCatalogProvider).search(query),
    );

final cardProvider = FutureProvider.autoDispose.family<CatalogEntry?, String>(
  (ref, cardId) => ref.watch(cardCatalogProvider).find(cardId),
);

typedef CardPrices = ({List<ActiveListing> listings, List<PricePoint> sales});

final cardPricesProvider = FutureProvider.autoDispose
    .family<CardPrices, String>((ref, cardId) async {
      final source = ref.watch(pricingProvider);
      final (listings, sales) = await (
        source.activeListings(cardId),
        source.soldHistory(cardId),
      ).wait;
      return (listings: listings, sales: sales);
    });
