import '../models/card_set.dart';
import '../models/trading_card.dart';
import 'card_catalog.dart';

class MockCardCatalog implements CardCatalog {
  const MockCardCatalog();

  static const _topps = CardSet(id: 'topps', sportId: 'mlb', name: 'Topps');
  static const _update = CardSet(
    id: 'topps-update',
    sportId: 'mlb',
    name: 'Topps Update',
  );
  static const _upperDeck = CardSet(
    id: 'upper-deck',
    sportId: 'mlb',
    name: 'Upper Deck',
  );
  static const _sp = CardSet(id: 'sp', sportId: 'mlb', name: 'SP');

  static const _entries = [
    CatalogEntry(
      set: _update,
      card: TradingCard(
        id: 'trout-2011',
        setId: 'topps-update',
        player: 'Mike Trout',
        year: 2011,
        number: 'US175',
      ),
    ),
    CatalogEntry(
      set: _update,
      card: TradingCard(
        id: 'trout-2011-gold',
        setId: 'topps-update',
        player: 'Mike Trout',
        year: 2011,
        number: 'US175',
        variant: 'Gold',
      ),
    ),
    CatalogEntry(
      set: _update,
      card: TradingCard(
        id: 'acuna-2018',
        setId: 'topps-update',
        player: 'Ronald Acuña Jr.',
        year: 2018,
        number: 'US250',
      ),
    ),
    CatalogEntry(
      set: _upperDeck,
      card: TradingCard(
        id: 'griffey-1989',
        setId: 'upper-deck',
        player: 'Ken Griffey Jr.',
        year: 1989,
        number: '1',
      ),
    ),
    CatalogEntry(
      set: _sp,
      card: TradingCard(
        id: 'jeter-1993',
        setId: 'sp',
        player: 'Derek Jeter',
        year: 1993,
        number: '279',
      ),
    ),
    CatalogEntry(
      set: _topps,
      card: TradingCard(
        id: 'mantle-1952',
        setId: 'topps',
        player: 'Mickey Mantle',
        year: 1952,
        number: '311',
      ),
    ),
  ];

  @override
  Future<List<CatalogEntry>> search(String query) async {
    final words = _normalize(query).split(' ').where((w) => w.isNotEmpty);
    if (words.isEmpty) return const [];
    return [
      for (final entry in _entries)
        if (words.every(
          _normalize('${entry.card.player} ${entry.description}').contains,
        ))
          entry,
    ];
  }

  @override
  Future<CatalogEntry?> find(String cardId) async =>
      _entries.where((entry) => entry.card.id == cardId).firstOrNull;

  /// Lets `acuna` match `Acuña`.
  static String _normalize(String text) =>
      text.toLowerCase().replaceAll('ñ', 'n').replaceAll(RegExp(r'\s+'), ' ');
}
