import '../models/card_set.dart';
import '../models/trading_card.dart';

/// A card along with the set it belongs to, which is needed to describe it.
class CatalogEntry {
  const CatalogEntry({required this.card, required this.set});

  final TradingCard card;
  final CardSet set;

  /// For example `2011 Topps Update #US175 Gold`.
  String get description =>
      ['${card.year} ${set.name} #${card.number}', ?card.variant].join(' ');
}

abstract interface class CardCatalog {
  /// Whether [search] needs a signed-in user.
  bool get searchNeedsSignIn;

  /// Cards matching every word in [query], in any order. Empty if [query] is
  /// blank.
  Future<List<CatalogEntry>> search(String query);

  /// Cards that could be the one [photoText] was read from, best match first.
  Future<List<CatalogEntry>> identify(String photoText);

  /// The card with this id, or null if there is none.
  Future<CatalogEntry?> find(String cardId);
}
