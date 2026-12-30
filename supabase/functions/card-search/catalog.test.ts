// Run with: node --test supabase/functions/card-search/
import assert from 'node:assert/strict';
import { test } from 'node:test';

import {
  type AspectDistribution,
  type Item,
  bareSetName,
  bestMatches,
  candidates,
  cleanNumber,
  detailedCards,
  listedCard,
  matchesQuery,
  narrowerQueries,
  normalizeQuery,
  sameCard,
  seasonYear,
} from './catalog.ts';

function item(aspects: Record<string, string>): Item {
  return {
    localizedAspects: Object.entries(aspects).map(([name, value]) => ({
      name,
      value,
    })),
  };
}

// As eBay returned them for "mike trout 2011 topps update" on 2026-12-20.
const troutAspects = {
  'Player/Athlete': 'MIKE TROUT',
  Set: '2011 TOPPS UPDATE',
  'Card Number': 'US175',
  Season: '2011',
  Sport: 'Baseball',
};
const distributions: AspectDistribution[] = [
  {
    localizedAspectName: 'Set',
    aspectValueDistributions: [
      { localizedAspectValue: '2011 Topps', matchCount: 418 },
      { localizedAspectValue: '2011 Topps Update Series', matchCount: 587 },
      { localizedAspectValue: '2020 Topps Project 2020', matchCount: 2926 },
    ],
  },
  {
    localizedAspectName: 'Player/Athlete',
    aspectValueDistributions: [
      { localizedAspectValue: 'Mike Trout', matchCount: 3639 },
      { localizedAspectValue: 'Ronald Acuña Jr.', matchCount: 44093 },
    ],
  },
];

test('reads years from seasons and set names', () => {
  assert.equal(seasonYear('2011'), 2011);
  assert.equal(seasonYear('2019-20'), 2019);
  assert.equal(seasonYear('1989 Upper Deck'), 1989);
  assert.equal(seasonYear('Topps Update'), null);
  assert.equal(seasonYear(null), null);
});

test('tidies set names and card numbers', () => {
  assert.equal(bareSetName('2011 Topps Update Series'), 'Topps Update');
  assert.equal(bareSetName('1989 Upper Deck'), 'Upper Deck');
  assert.equal(bareSetName('2024 Topps Series 1'), 'Topps Series 1');
  assert.equal(bareSetName('2019-20 Panini Prizm'), 'Panini Prizm');
  assert.equal(cleanNumber('#us 175'), 'US175');
  assert.equal(cleanNumber('T87-1'), 'T87-1');
});

test('reads a listing, preferring the summary’s spelling', () => {
  assert.deepEqual(listedCard(item(troutAspects), distributions), {
    sport: 'Baseball',
    player: 'Mike Trout',
    year: 2011,
    setName: 'Topps Update',
    number: 'US175',
    variant: null,
  });
  // A set name without its year still finds the summary's.
  assert.equal(
    listedCard(item({ ...troutAspects, Set: 'Topps Update' }), distributions)
      ?.setName,
    'Topps Update',
  );
});

test('without a summary, fixes all-caps names but keeps mixed case', () => {
  const card = listedCard(
    item({ ...troutAspects, 'Player/Athlete': "RYAN O'HEARN" }),
  );
  assert.equal(card?.player, "Ryan O'Hearn");
  assert.equal(card?.setName, 'Topps Update');
  assert.equal(
    listedCard(item({ ...troutAspects, 'Player/Athlete': 'Ronald Acuña Jr.' }))
      ?.player,
    'Ronald Acuña Jr.',
  );
});

test('reads parallels, treating [Base] as the base card', () => {
  assert.equal(
    listedCard(item({ ...troutAspects, 'Parallel/Variety': '[Base]' }))
      ?.variant,
    null,
  );
  assert.equal(
    listedCard(item({ ...troutAspects, 'Parallel/Variety': 'Gold' }))?.variant,
    'Gold',
  );
});

test('skips listings that can’t be one known card', () => {
  const { 'Card Number': _, ...noNumber } = troutAspects;
  assert.equal(listedCard(item(noNumber)), null);
  assert.equal(
    listedCard(
      item({ ...troutAspects, 'Original/Licensed Reprint': 'Licensed Reprint' }),
    ),
    null,
  );
  assert.equal(
    listedCard(item({ ...troutAspects, Autographed: 'Yes' })),
    null,
  );
  assert.equal(
    listedCard(item({ ...troutAspects, 'Player/Athlete': 'Trout / Harper' })),
    null,
  );
  assert.equal(listedCard(item({ ...troutAspects, Sport: 'Soccer' })), null);
  const { Sport: _sport, ...noSport } = troutAspects;
  assert.equal(listedCard(item(noSport)), null);
  assert.equal(
    listedCard({ ...item(noSport), title: 'Mike Trout Angels' })?.sport,
    'Baseball',
  );
});

const mahomesAspects = {
  'Player/Athlete': 'Patrick Mahomes II',
  Set: '2023 Panini Donruss Football',
  'Card Number': 'D-6',
  Season: '2023',
  Sport: 'Football',
};

test('reads football cards, and names their inserts', () => {
  const base = listedCard(item(mahomesAspects))!;
  assert.equal(base.sport, 'Football');
  assert.equal(base.setName, 'Panini Donruss');
  const variant = (title: string, aspects = {}) =>
    listedCard({ ...item({ ...mahomesAspects, ...aspects }), title })?.variant;
  assert.equal(variant('2023 Donruss Patrick Mahomes DOWNTOWN! #D-6'), 'Downtown');
  assert.equal(variant('2023 Donruss Mahomes', { 'Insert Set': 'Downtown!' }), 'Downtown');
  assert.equal(
    variant('2023 Donruss Downtown', { 'Parallel/Variety': 'Downtown!' }),
    'Downtown',
  );
  assert.equal(
    variant('2023 Donruss Downtown', { 'Parallel/Variety': 'Gold' }),
    'Downtown Gold',
  );
});

test('counts Donruss and Panini Donruss as one set', () => {
  const card = listedCard(item(mahomesAspects))!;
  const short = { ...card, setName: 'Donruss' };
  assert.ok(sameCard(card, short));
  assert.ok(!sameCard(card, { ...card, setName: 'Donruss Optic' }));
  const plain = { ...card, number: '8' };
  assert.ok(!sameCard(plain, { ...plain, variant: 'Downtown' }));
  assert.ok(matchesQuery(short, 'mahomes 2023 panini donruss football'));
});

test('matches query words, ignoring filler such as rookie', () => {
  const trout = listedCard(item(troutAspects), distributions)!;
  assert.ok(matchesQuery(trout, 'mike trout 2011 topps update'));
  assert.ok(matchesQuery(trout, 'Trout rookie US175'));
  assert.ok(!matchesQuery(trout, 'trout 2012'));
  assert.ok(!matchesQuery(trout, 'trout chrome'));
});

test('groups listings by card, most listed first', () => {
  const items = [
    // Only one listing says this, so it comes after better-supported cards.
    item({ ...troutAspects, 'Card Number': 'US-1755' }),
    item(troutAspects),
    item({ ...troutAspects, 'Card Number': '#US-175' }),
    item({ ...troutAspects, Set: '2011 Topps Update Series' }),
    item({ ...troutAspects, 'Parallel/Variety': 'Gold' }),
    item({ ...troutAspects, 'Parallel/Variety': 'Gold' }),
  ];
  assert.deepEqual(
    candidates(detailedCards(items, distributions)).map((c) => [
      c.setName,
      c.number,
      c.variant,
      c.listings,
    ]),
    [
      ['Topps Update', 'US175', null, 3],
      ['Topps Update', 'US175', 'Gold', 2],
      ['Topps Update', 'US-1755', null, 1],
    ],
  );
});

// From the first live searches, on 2026-12-23.
test('counts one card once, whatever sellers call its set', () => {
  const listed = (setName: string, number: string, variant?: string) => ({
    card: {
      player: 'Josiah Hartshorn',
      year: 2025,
      setName,
      number,
      variant: variant ?? null,
    },
    imageUrl: null,
  });
  assert.deepEqual(
    candidates([
      listed('Bowman Chrome', 'BDC-21'),
      listed('Bowman Draft', 'BDC-21', 'Chrome'),
      listed('Bowman Draft', 'BDC21', 'Chrome'),
      listed('Bowman Draft', 'BDC-21', 'Refractor'),
      listed('Bowman Chrome', 'BDC-21', 'Chrome Refractor'),
      // Too short to be one set's alone.
      listed('Topps', '21'),
      listed('Topps Chrome', '21'),
    ]).map((c) => [c.setName, c.number, c.variant, c.listings]),
    [
      ['Bowman Draft', 'BDC-21', 'Chrome', 3],
      ['Bowman Draft', 'BDC-21', 'Refractor', 2],
      ['Topps', '21', null, 1],
      ['Topps Chrome', '21', null, 1],
    ],
  );
});

test('tidies what sellers put in the wrong place', () => {
  const read = (aspects: Record<string, string>, title?: string) =>
    listedCard({ ...item({ ...troutAspects, ...aspects }), title });
  assert.equal(read({ Set: '2011 Topps Pro Debut Baseball' })?.setName, 'Topps Pro Debut');
  // Chrome is in the set's name, so it isn't a parallel.
  assert.equal(
    read({ Set: '2011 Topps Chrome', 'Parallel/Variety': 'Chrome' })?.variant,
    null,
  );
  assert.equal(read({ 'Parallel/Variety': 'Chrome (Base)' })?.variant, 'Chrome');
  assert.equal(read({ 'Parallel/Variety': 'Single' })?.variant, null);
  // The year as the number, and more than one card.
  assert.equal(read({ 'Card Number': '2011' }), null);
  assert.equal(read({}, '2011 Topps Update Mike Trout US175 Lot of 3'), null);
  assert.ok(read({}, '2011 Topps Update Mike Trout US175'));
});

test('counts Topps as Topps Series 1, if another listing says so', () => {
  const listed = (setName: string, number = '27') => ({
    card: { player: 'Mike Trout', year: 2022, setName, number, variant: null },
    imageUrl: null,
  });
  assert.deepEqual(
    candidates([
      listed('Topps'),
      listed('Topps Series 1'),
      listed('Topps Chrome'),
      listed('Topps', '500'),
    ]).map((c) => [c.setName, c.number, c.listings]),
    [
      ['Topps Series 1', '27', 2],
      ['Topps Chrome', '27', 1],
      ['Topps', '500', 1],
    ],
  );
});

test('leaves grades out of searches', () => {
  assert.equal(normalizeQuery('Trout PSA 10'), 'trout');
  assert.equal(normalizeQuery('bgs 9.5 trout 2011 US175'), 'trout 2011 us175');
  assert.equal(normalizeQuery('griffey 1989 PSA Gem Mint 10'), 'griffey 1989');
  assert.equal(normalizeQuery('psa 1989 griffey'), '1989 griffey');
  assert.equal(normalizeQuery('PSA 10'), '');
});

test('offers close matches only when nothing fits exactly', () => {
  const trout = listedCard(item(troutAspects), distributions)!;
  const griffey = {
    player: 'Ken Griffey Jr.',
    year: 1989,
    setName: 'Upper Deck',
    number: '1',
    variant: null,
  };
  const search = (query: string) => {
    const { matches, close } = bestMatches([trout, griffey], query, (c) => c);
    return [matches.map((card) => card.player), close];
  };
  assert.deepEqual(search('trout 2011'), [['Mike Trout'], false]);
  // Typos: a letter wrong, missing or extra, or two swapped.
  assert.deepEqual(search('mike truot'), [['Mike Trout'], true]);
  assert.deepEqual(search('grifey'), [['Ken Griffey Jr.'], true]);
  assert.deepEqual(search('griffeyy 1989'), [['Ken Griffey Jr.'], true]);
  // The wrong year or set, but the right player.
  assert.deepEqual(search('trout 2012'), [['Mike Trout'], true]);
  // Another player from the same set is not close.
  assert.deepEqual(search('smithson 2011 topps update'), [[], false]);
  assert.deepEqual(search('2012 topps'), [[], false]);
});

test('narrows a broad search to the sets listed most', () => {
  assert.deepEqual(narrowerQueries('trout', 0, distributions), [
    'trout 2020 Topps Project 2020',
    'trout 2011 Topps Update Series',
    'trout 2011 Topps',
  ]);
  // Enough cards already, a year already given, or no sets to try.
  assert.deepEqual(narrowerQueries('trout', 20, distributions), []);
  assert.deepEqual(narrowerQueries('trout 2011', 0, distributions), []);
  assert.deepEqual(narrowerQueries('trout', 0, []), []);
});

test('knows the same card despite spelling', () => {
  const a = listedCard(item(troutAspects))!;
  const b = { ...a, player: 'mike trout', number: 'US-175' };
  assert.ok(sameCard(a, b));
  assert.ok(!sameCard(a, { ...a, variant: 'Gold' }));
});

test('counts Silver and Silver Prizm as one parallel', () => {
  const card = (setName: string, variant: string | null) => ({
    player: 'Joe Burrow', year: 2021, setName, number: '273', variant,
  });
  assert.ok(sameCard(card('Panini Prizm', 'Silver'), card('Prizm', 'Silver Prizm')));
  assert.ok(!sameCard(card('Panini Prizm', 'Silver'), card('Panini Prizm', 'Blue Prizm')));
  // Mosaic's own parallel isn't its base card.
  assert.ok(!sameCard(card('Panini Mosaic', null), card('Panini Mosaic', 'Mosaic Prizm')));
});

test('needs more than the maker for a set', () => {
  assert.equal(listedCard(item({ ...mahomesAspects, Set: '2023 Panini' })), null);
});

test('counts an insert once, whether or not sellers name it', () => {
  // As saved twice on 2026-12-30.
  const card = (number: string, variant: string | null) => ({
    sport: 'Football' as const, player: 'Joe Burrow', year: 2023,
    setName: 'Panini Prizm', number, variant,
  });
  assert.ok(sameCard(card('F8', 'Fireworks Green Ice'), card('F8', 'Green Ice Prizm')));
  assert.ok(sameCard(card('PB-1', 'Prizm Break Green'), card('PB-1', 'Green')));
  assert.ok(sameCard(card('D-6', 'Downtown'), card('D-6', null)));
  // Still another parallel, or without letters, another card.
  assert.ok(!sameCard(card('PO-3', 'Portals'), card('PO-3', 'Portals Green Ice')));
  assert.ok(!sameCard(card('8', 'Downtown'), card('8', null)));

  const listed = [card('PB-1', 'Green'), card('PB-1', 'Green'), card('PB-1', 'Prizm Break Green')]
    .map((c) => ({ card: c, imageUrl: null }));
  const found = candidates(listed);
  assert.equal(found.length, 1);
  assert.equal(found[0].variant, 'Prizm Break Green');
  assert.equal(found[0].listings, 3);
});
