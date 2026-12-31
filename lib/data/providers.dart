import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../models/active_listing.dart';
import '../models/card_price.dart';
import '../models/collection.dart';
import '../models/grade.dart';
import '../models/value_history.dart';
import 'auth_service.dart';
import 'card_catalog.dart';
import 'card_photo_reader.dart';
import 'collection_repository.dart';
import 'ebay_pricing_provider.dart';
import 'pricing_provider.dart';
import 'supabase_card_catalog.dart';

/// The catalog in Supabase, which grows from eBay listings as people search.
final cardCatalogProvider = Provider<CardCatalog>(
  (ref) => SupabaseCardCatalog(Supabase.instance.client),
);

/// Live eBay listings and the asking prices saved from them.
final pricingProvider = Provider<PricingProvider>(
  (ref) => EbayPricingProvider(Supabase.instance.client),
);

final cardPhotoReaderProvider = Provider<CardPhotoReader>(
  (ref) => const DeviceCardPhotoReader(),
);

final cardSearchProvider = FutureProvider.autoDispose
    .family<SearchResults, String>(
      (ref, query) => ref.watch(cardCatalogProvider).search(query),
    );

final cardProvider = FutureProvider.autoDispose.family<CatalogEntry?, String>(
  (ref, cardId) => ref.watch(cardCatalogProvider).find(cardId),
);

enum ListingsStatus {
  loaded,

  /// Listings need a signed-in user, and nobody is signed in.
  signedOut,

  /// Listings failed to load. Saved prices may still have loaded.
  failed,
}

class CardPrices {
  const CardPrices({
    required this.asking,
    this.sold = const [],
    this.listings = const [],
    this.listingsStatus = ListingsStatus.loaded,
  });

  /// Typical asking prices, newest first.
  final List<AskingPrice> asking;

  /// Typical sold prices, newest first. Empty if the latest is out of date.
  final List<SoldPrice> sold;

  /// Empty unless [listingsStatus] is [ListingsStatus.loaded].
  final List<ActiveListing> listings;
  final ListingsStatus listingsStatus;
}

/// A card's prices. Fails only if the saved prices do; listings fail on their
/// own.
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

      // Listings first, since fetching them saves today's asking prices.
      final (listed, status) = await listings();
      final (asking, sold) = await (
        source.askingPrices(cardId),
        ref.watch(_currentSoldProvider(cardId).future),
      ).wait;
      // A list this card was opened from may be showing an older price.
      if (status == ListingsStatus.loaded && ref.mounted) {
        ref.invalidate(savedPriceProvider(cardId));
      }
      return CardPrices(
        asking: asking,
        sold: sold,
        listings: listed,
        listingsStatus: status,
      );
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

/// A card's asking prices, newest first, looked up on eBay again if none were
/// saved today. Falls back to older prices if that fails.
final _currentAskingProvider = FutureProvider.autoDispose
    .family<List<AskingPrice>, String>((ref, cardId) async {
      final source = ref.watch(pricingProvider);
      final saved = await source.askingPrices(cardId);
      final now = DateTime.now().toUtc();
      final today = DateTime(now.year, now.month, now.day);
      final latest = saved.firstOrNull;
      if (latest != null && !latest.date.isBefore(today)) return saved;
      try {
        await source.activeListings(cardId);
        return await source.askingPrices(cardId);
      } catch (_) {
        return saved;
      }
    });

/// A card's sold prices, newest first, at the grades where the latest is recent
/// enough to go by.
final _currentSoldProvider = FutureProvider.autoDispose
    .family<List<SoldPrice>, String>((ref, cardId) async {
      final saved = await ref.watch(pricingProvider).soldPrices(cardId);
      final now = DateTime.now();
      final current = {
        for (final price in saved)
          if (price.isCurrent(now)) price.grade,
      };
      return saved.where((p) => current.contains(p.grade)).toList();
    });

/// A card's prices at a grade, newest first: sold prices if it has any, or else
/// asking prices. Never both, since going from one to the other would look like
/// a change in value.
final _gradePricesProvider = FutureProvider.autoDispose
    .family<List<CardPrice>, (String cardId, Grade grade)>((ref, key) async {
      final (cardId, grade) = key;
      final sold = await ref.watch(_currentSoldProvider(cardId).future);
      final atGrade = sold.where((p) => p.grade == grade).toList();
      if (atGrade.isNotEmpty) return atGrade;
      final asking = await ref.watch(_currentAskingProvider(cardId).future);
      return asking.where((p) => p.grade == grade).toList();
    });

/// What one copy of a card at a grade is worth: what it typically sells for, or
/// else lists for, or null if it has no price at that grade.
final cardValueProvider = FutureProvider.autoDispose
    .family<CardPrice?, (String cardId, Grade grade)>(
      (ref, key) async =>
          (await ref.watch(_gradePricesProvider(key).future)).firstOrNull,
    );

/// The price to list a card with before it is opened: the last one saved, for a
/// raw copy if there is one, or else the grade with the most listings, and what
/// it sold for at that grade if known. Null if none is saved. Never calls eBay.
final savedPriceProvider = FutureProvider.autoDispose
    .family<CardPrice?, String>((ref, cardId) async {
      final (sold, saved) = await (
        ref.watch(_currentSoldProvider(cardId).future),
        ref.watch(pricingProvider).askingPrices(cardId),
      ).wait;
      final latest = saved.where((p) => p.date == saved.first.date).toList()
        ..sort((a, b) => b.listings.compareTo(a.listings));
      final asking =
          latest.where((p) => p.grade.isRaw).firstOrNull ?? latest.firstOrNull;
      return sold.where((p) => p.grade.isRaw).firstOrNull ??
          sold.where((p) => p.grade == asking?.grade).firstOrNull ??
          asking ??
          sold.firstOrNull;
    });

/// Looks a card up on eBay so that [savedPriceProvider] has a price to show, as
/// opening the card does. For cards on screen with no price saved; each costs
/// an eBay call, so one that scrolls past quickly isn't looked up, and none is
/// looked up twice. Does nothing when signed out, if listings need sign-in.
final priceLookupProvider = FutureProvider.autoDispose.family<void, String>((
  ref,
  cardId,
) async {
  final source = ref.watch(pricingProvider);
  final signedIn = ref.watch(currentUserProvider) != null;
  if (source.listingsNeedSignIn && !signedIn) return;
  final lookups = ref.watch(_priceLookupsProvider);
  if (lookups.done.contains(cardId)) return;

  final stayed = Completer<void>();
  final timer = Timer(const Duration(milliseconds: 400), stayed.complete);
  ref.onDispose(timer.cancel);
  await stayed.future;

  await lookups.takeTurn();
  try {
    if (!ref.mounted) return;
    await source.activeListings(cardId);
    lookups.done.add(cardId);
  } finally {
    lookups.endTurn();
  }
  if (ref.mounted) ref.invalidate(savedPriceProvider(cardId));
}, retry: (count, error) => null);

final _priceLookupsProvider = Provider((ref) => _PriceLookups());

/// Keeps a page of results from calling eBay for every card at once.
class _PriceLookups {
  static const _atOnce = 4;

  /// Cards looked up since the app opened.
  final done = <String>{};
  final _waiting = <Completer<void>>[];
  var _running = 0;

  Future<void> takeTurn() async {
    if (_running < _atOnce) {
      _running++;
      return;
    }
    final turn = Completer<void>();
    _waiting.add(turn);
    await turn.future;
  }

  /// Hands the turn to the next in line, if any.
  void endTurn() {
    if (_waiting.isEmpty) {
      _running--;
    } else {
      _waiting.removeAt(0).complete();
    }
  }
}

class ValuedItem {
  const ValuedItem({required this.item, this.entry, this.price});

  final CollectionItem item;

  /// Null if the card has left the catalog.
  final CatalogEntry? entry;

  /// Null if there is no price for the card at this grade.
  final CardPrice? price;

  int? get unitCents => price?.priceCents;

  int? get totalCents => unitCents == null ? null : unitCents! * item.quantity;
}

/// Some of the user's cards and what they add up to.
class CardsValue {
  const CardsValue({required this.items});

  final List<ValuedItem> items;

  int get totalCents =>
      items.fold(0, (sum, item) => sum + (item.totalCents ?? 0));

  int get cardCount => items.fold(0, (sum, item) => sum + item.item.quantity);

  /// Copies with no price, left out of [totalCents].
  int get unpricedCount => items
      .where((item) => item.price == null)
      .fold(0, (sum, item) => sum + item.item.quantity);

  /// Copies counted at an asking price, having no sold price.
  int get askingCount => items
      .where((item) => item.price is AskingPrice)
      .fold(0, (sum, item) => sum + item.item.quantity);

  /// What [totalCents] is made of, to follow a count of cards.
  String get basis {
    final asking = askingCount;
    if (asking == cardCount - unpricedCount) {
      return 'at typical eBay asking prices';
    }
    return asking == 0
        ? 'at typical sold prices'
        : 'at typical sold prices, or asking prices for $asking';
  }

  /// Copies whose price rests on very few sales or listings, counted in [totalCents].
  int get roughCount => items
      .where((item) => item.price?.isRough ?? false)
      .fold(0, (sum, item) => sum + item.item.quantity);
}

/// One collection's cards, sorted by player.
class CollectionValue extends CardsValue {
  const CollectionValue({required this.collection, required super.items});

  final Collection collection;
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
                ValuedItem(item: item, entry: result.$1, price: result.$2),
          ),
      ]);
      items.sort(
        (a, b) =>
            (a.entry?.card.player ?? '').compareTo(b.entry?.card.player ?? ''),
      );
      return CollectionValue(collection: contents.collection, items: items);
    });

/// Loads the user's collections, cards and prices again. As when the app opens,
/// a card is looked up on eBay only if it has no price saved today.
void refreshCards(void Function(ProviderOrFamily) invalidate) {
  invalidate(collectionsProvider);
  invalidate(cardProvider);
  invalidate(_currentAskingProvider);
  invalidate(_currentSoldProvider);
}

/// The cards in all the user's collections, most valuable first.
final allCardsProvider = FutureProvider.autoDispose<CardsValue>((ref) async {
  final all = await ref.watch(collectionsProvider.future);
  final values = await Future.wait([
    for (final contents in all)
      ref.watch(collectionValueProvider(contents.collection.id).future),
  ]);
  final items = [for (final value in values) ...?value?.items]
    ..sort((a, b) => (b.totalCents ?? -1).compareTo(a.totalCents ?? -1));
  return CardsValue(items: items);
});

/// What the user's cards today would have added up to on earlier days, newest
/// first.
final valueHistoryProvider = FutureProvider.autoDispose<List<ValuePoint>>((
  ref,
) async {
  final cards = await ref.watch(allCardsProvider.future);
  return valueHistory(
    await Future.wait([
      for (final ValuedItem(:item, :price) in cards.items)
        if (price != null)
          ref
              .watch(_gradePricesProvider((item.cardId, item.grade)).future)
              .then((prices) => (quantity: item.quantity, prices: prices)),
    ]),
  );
});
