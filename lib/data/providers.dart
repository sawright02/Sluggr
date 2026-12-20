import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../models/active_listing.dart';
import '../models/collection.dart';
import '../models/grade.dart';
import '../models/price_point.dart';
import 'auth_service.dart';
import 'card_catalog.dart';
import 'card_photo_reader.dart';
import 'collection_repository.dart';
import 'ebay_pricing_provider.dart';
import 'mock_pricing_provider.dart';
import 'pricing_provider.dart';
import 'supabase_card_catalog.dart';

/// The catalog in Supabase, which grows from eBay listings as people search.
final cardCatalogProvider = Provider<CardCatalog>(
  (ref) => SupabaseCardCatalog(Supabase.instance.client),
);

/// Live eBay listings; sold history is still sample data.
final pricingProvider = Provider<PricingProvider>(
  (ref) => EbayPricingProvider(
    Supabase.instance.client.functions,
    sales: const MockPricingProvider(),
  ),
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

enum ListingsStatus {
  loaded,

  /// Listings need a signed-in user, and nobody is signed in.
  signedOut,

  /// Listings failed to load. Sales may still have loaded.
  failed,
}

class CardPrices {
  const CardPrices({
    required this.sales,
    this.listings = const [],
    this.listingsStatus = ListingsStatus.loaded,
  });

  /// Newest first.
  final List<PricePoint> sales;

  /// Empty unless [listingsStatus] is [ListingsStatus.loaded].
  final List<ActiveListing> listings;
  final ListingsStatus listingsStatus;
}

/// A card's prices. Fails only if sales fail; listings fail on their own.
final cardPricesProvider = FutureProvider.autoDispose
    .family<CardPrices, String>((ref, cardId) async {
      final source = ref.watch(pricingProvider);
      final signedIn = ref.watch(currentUserProvider) != null;

      Future<(List<ActiveListing>, ListingsStatus)> listings() async {
        if (source.listingsNeedSignIn && !signedIn) {
          return (const <ActiveListing>[], ListingsStatus.signedOut);
        }
        try {
          return (await source.activeListings(cardId), ListingsStatus.loaded);
        } catch (_) {
          return (const <ActiveListing>[], ListingsStatus.failed);
        }
      }

      final ((listed, status), sales) = await (
        listings(),
        source.soldHistory(cardId),
      ).wait;
      return CardPrices(sales: sales, listings: listed, listingsStatus: status);
    });

// Accounts and collections ----------------------------------------------

final authServiceProvider = Provider<AuthService>(
  (ref) => SupabaseAuthService(Supabase.instance.client.auth),
);

final collectionRepositoryProvider = Provider<CollectionRepository>(
  (ref) => SupabaseCollectionRepository(Supabase.instance.client),
);

/// The signed-in user, or null.
final currentUserProvider = NotifierProvider<CurrentUser, AppUser?>(
  CurrentUser.new,
);

class CurrentUser extends Notifier<AppUser?> {
  @override
  AppUser? build() {
    final auth = ref.watch(authServiceProvider);
    final subscription = auth.userChanges.listen((user) => state = user);
    ref.onDispose(subscription.cancel);
    return auth.currentUser;
  }
}

/// The signed-in user's collections; empty when signed out. Invalidate after
/// changing them.
final collectionsProvider =
    FutureProvider.autoDispose<List<CollectionContents>>((ref) async {
      if (ref.watch(currentUserProvider) == null) return const [];
      return ref.watch(collectionRepositoryProvider).collections();
    });

/// What one copy of a card at a grade is worth: its latest sale at that
/// grade, or null if it has none.
final cardValueProvider = FutureProvider.autoDispose
    .family<int?, (String cardId, Grade grade)>((ref, key) async {
      final (cardId, grade) = key;
      final sales = await ref.watch(pricingProvider).soldHistory(cardId);
      return sales.where((sale) => sale.grade == grade).firstOrNull?.priceCents;
    });

class ValuedItem {
  const ValuedItem({required this.item, this.entry, this.unitCents});

  final CollectionItem item;

  /// Null if the card has left the catalog.
  final CatalogEntry? entry;

  /// Null if there is no price for the card at this grade.
  final int? unitCents;

  int? get totalCents => unitCents == null ? null : unitCents! * item.quantity;
}

class CollectionValue {
  const CollectionValue({required this.collection, required this.items});

  final Collection collection;

  /// Sorted by player.
  final List<ValuedItem> items;

  int get totalCents =>
      items.fold(0, (sum, item) => sum + (item.totalCents ?? 0));

  int get cardCount => items.fold(0, (sum, item) => sum + item.item.quantity);

  /// Copies with no price, left out of [totalCents].
  int get unpricedCount => items
      .where((item) => item.unitCents == null)
      .fold(0, (sum, item) => sum + item.item.quantity);
}

/// A collection with each card's value, or null if there is no such
/// collection.
final collectionValueProvider = FutureProvider.autoDispose
    .family<CollectionValue?, String>((ref, collectionId) async {
      final all = await ref.watch(collectionsProvider.future);
      final contents = all
          .where((c) => c.collection.id == collectionId)
          .firstOrNull;
      if (contents == null) return null;
      final items = await Future.wait([
        for (final item in contents.items)
          (
            ref.watch(cardProvider(item.cardId).future),
            ref.watch(cardValueProvider((item.cardId, item.grade)).future),
          ).wait.then(
            (result) =>
                ValuedItem(item: item, entry: result.$1, unitCents: result.$2),
          ),
      ]);
      items.sort(
        (a, b) =>
            (a.entry?.card.player ?? '').compareTo(b.entry?.card.player ?? ''),
      );
      return CollectionValue(collection: contents.collection, items: items);
    });
