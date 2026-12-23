import '../models/card_set.dart';
import '../models/trading_card.dart';
import 'card_catalog.dart';
import 'card_matcher.dart';
import 'sample_cards.dart';

class MockCardCatalog implements CardCatalog {
  const MockCardCatalog();

  static const _topps = CardSet(
    id: SampleSets.topps,
    sportId: 'baseball',
    name: 'Topps',
  );
  static const _update = CardSet(
    id: SampleSets.toppsUpdate,
    sportId: 'baseball',
    name: 'Topps Update',
  );
  static const _upperDeck = CardSet(
    id: SampleSets.upperDeck,
    sportId: 'baseball',
    name: 'Upper Deck',
  );
  static const _sp = CardSet(
    id: SampleSets.sp,
    sportId: 'baseball',
    name: 'SP',
  );

  static const _entries = [
    CatalogEntry(
      set: _update,
      card: TradingCard(
        id: SampleCards.trout2011,
        setId: SampleSets.toppsUpdate,
        player: 'Mike Trout',
        year: 2011,
        number: 'US175',
      ),
    ),
    CatalogEntry(
      set: _update,
      card: TradingCard(
        id: SampleCards.trout2011Gold,
        setId: SampleSets.toppsUpdate,
        player: 'Mike Trout',
        year: 2011,
        number: 'US175',
        variant: 'Gold',
      ),
    ),
    CatalogEntry(
      set: _update,
      card: TradingCard(
        id: SampleCards.acuna2018,
        setId: SampleSets.toppsUpdate,
        player: 'Ronald Acuña Jr.',
        year: 2018,
        number: 'US250',
      ),
    ),
    CatalogEntry(
      set: _upperDeck,
      card: TradingCard(
        id: SampleCards.griffey1989,
        setId: SampleSets.upperDeck,
        player: 'Ken Griffey Jr.',
        year: 1989,
        number: '1',
      ),
    ),
    CatalogEntry(
      set: _sp,
      card: TradingCard(
        id: SampleCards.jeter1993,
        setId: SampleSets.sp,
        player: 'Derek Jeter',
        year: 1993,
        number: '279',
      ),
    ),
    CatalogEntry(
      set: _topps,
      card: TradingCard(
        id: SampleCards.mantle1952,
        setId: SampleSets.topps,
        player: 'Mickey Mantle',
        year: 1952,
        number: '311',
      ),
    ),
  ];

  @override
  bool get searchNeedsSignIn => false;

  @override
  Future<SearchResults> search(String query) async {
    final words = foldText(query).split(' ').where((w) => w.isNotEmpty);
    if (words.isEmpty) return const SearchResults([]);
    return SearchResults([
      for (final entry in _entries)
        if (words.every(
          foldText('${entry.card.player} ${entry.description}').contains,
        ))
          entry,
    ]);
  }

  @override
  Future<List<CatalogEntry>> identify(String photoText) async =>
      rankMatches(photoText, _entries);

  @override
  Future<CatalogEntry?> find(String cardId) async =>
      _entries.where((entry) => entry.card.id == cardId).firstOrNull;
}
