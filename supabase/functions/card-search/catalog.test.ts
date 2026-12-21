// Run with: node --test supabase/functions/card-search/
import assert from 'node:assert/strict';
import { test } from 'node:test';

import {
  type AspectDistribution,
  type Item,
  bareSetName,
  candidates,
  cleanNumber,
  listedCard,
  matchesQuery,
  narrowerQueries,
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
  assert.equal(listedCard(item({ ...troutAspects, Sport: 'Football' })), null);
  assert.ok(listedCard(item({ ...troutAspects, Sport: 'Baseball' })));
});

test('matches query words, ignoring filler such as rookie', () => {
  const trout = listedCard(item(troutAspects), distributions)!;
  assert.ok(matchesQuery(trout, 'mike trout 2011 topps update'));
  assert.ok(matchesQuery(trout, 'Trout rookie US175'));
  assert.ok(!matchesQuery(trout, 'trout 2012'));
  assert.ok(!matchesQuery(trout, 'trout chrome'));
});

test('groups listings into cards that enough of them agree on', () => {
  const items = [
    item(troutAspects),
    item({ ...troutAspects, 'Card Number': '#US-175' }),
    item({ ...troutAspects, Set: '2011 Topps Update Series' }),
    item({ ...troutAspects, 'Parallel/Variety': 'Gold' }),
    item({ ...troutAspects, 'Parallel/Variety': 'Gold' }),
    // Only one listing says this, so it isn't believed.
    item({ ...troutAspects, 'Card Number': 'US-1755' }),
    // Another player turned up by the search.
    item({ ...troutAspects, 'Player/Athlete': 'Bryce Harper', 'Card Number': 'US183' }),
    item({ ...troutAspects, 'Player/Athlete': 'Bryce Harper', 'Card Number': 'US183' }),
  ];
  const found = candidates(items, distributions, 'trout 2011 topps update');
  assert.deepEqual(
    found.map((c) => [c.player, c.setName, c.number, c.variant, c.listings]),
    [
      ['Mike Trout', 'Topps Update', 'US175', null, 3],
      ['Mike Trout', 'Topps Update', 'US175', 'Gold', 2],
    ],
  );
});

test('narrows a broad search to the sets listed most', () => {
  assert.deepEqual(narrowerQueries('trout', 0, distributions), [
    'trout 2020 Topps Project 2020',
    'trout 2011 Topps Update Series',
    'trout 2011 Topps',
  ]);
  // Enough cards already, a year already given, or no sets to try.
  assert.deepEqual(narrowerQueries('trout', 5, distributions), []);
  assert.deepEqual(narrowerQueries('trout 2011', 0, distributions), []);
  assert.deepEqual(narrowerQueries('trout', 0, []), []);
});

test('knows the same card despite spelling', () => {
  const a = listedCard(item(troutAspects))!;
  const b = { ...a, player: 'mike trout', number: 'US-175' };
  assert.ok(sameCard(a, b));
  assert.ok(!sameCard(a, { ...a, variant: 'Gold' }));
});
