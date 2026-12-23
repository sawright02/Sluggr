// Run with: node --test supabase/functions/card-search/
import assert from 'node:assert/strict';
import { test } from 'node:test';

import type { AspectDistribution } from './catalog.ts';
import { knownNames, titleCard } from './titles.ts';

function aspect(name: string, values: string[]): AspectDistribution {
  return {
    localizedAspectName: name,
    aspectValueDistributions: values.map((value) => ({
      localizedAspectValue: value,
      matchCount: 10,
    })),
  };
}

const known = knownNames([
  aspect('Player/Athlete', [
    'Mike Trout',
    'Bryce Harper',
    'Ken Griffey',
    'Ken Griffey Jr.',
    'Pete Crow-Armstrong',
    'Trout',
  ]),
  aspect('Set', ['2011 Topps Update Series', '2024 Topps Chrome', '2011 Topps']),
  aspect('Parallel/Variety', ['[Base]', 'Rookie', 'Diamond Anniversary']),
]);

/** The card as `player|year|set|number|variant`, or null. */
function read(title: string): string | null {
  const card = titleCard(title, known);
  return (
    card &&
    [card.player, card.year, card.setName, card.number, card.variant].join('|')
  );
}

test('reads titles, however sellers order and spell them', () => {
  const base = 'Mike Trout|2011|Topps Update|US175|';
  assert.equal(read('2011 Topps Update #US175 Mike Trout RC Rookie'), base);
  assert.equal(read('MIKE TROUT 2011 TOPPS UPDATE US175 PSA 10 GEM MINT'), base);
  assert.equal(read('2011 Topps Update Series - Mike Trout # US175 (RC)'), base);
  assert.equal(
    read('1989 Upper Deck Ken Griffey Jr. #1 Star Rookie HOF Mariners'),
    'Ken Griffey Jr.|1989|Upper Deck|1|',
  );
  assert.equal(
    read('2024 Topps Chrome Pete Crow-Armstrong #16 Chicago Cubs PSA 9'),
    'Pete Crow-Armstrong|2024|Topps Chrome|16|',
  );
});

test('reads parallels it knows', () => {
  assert.equal(
    read('2011 Topps Update Gold Mike Trout #US175 /2011'),
    'Mike Trout|2011|Topps Update|US175|Gold',
  );
  assert.equal(
    read('2011 Topps Update Diamond Anniversary Mike Trout #US175'),
    'Mike Trout|2011|Topps Update|US175|Diamond Anniversary',
  );
  assert.equal(
    read('2024 Topps Chrome Pete Crow-Armstrong #16 Blue Refractor 12/150'),
    'Pete Crow-Armstrong|2024|Topps Chrome|16|Blue Refractor',
  );
});

test('skips parallels it can’t name, rather than call them base', () => {
  assert.equal(read('2011 Topps Update Mike Trout #US175 Cognac'), null);
  assert.equal(read('2024 Topps Chrome Pete Crow-Armstrong #16 Aqua Wave'), null);
  assert.equal(read('2024 Topps Chrome Pete Crow-Armstrong #16 25/99'), null);
  assert.equal(
    read('2024 Topps Chrome Pete Crow-Armstrong #16 Aqua Refractor'),
    null,
  );
});

test('doesn’t take a team’s color for a parallel', () => {
  assert.equal(
    read('2011 Topps Bryce Harper #12 vs Boston Red Sox'),
    'Bryce Harper|2011|Topps|12|',
  );
});

test('skips sets it can’t place', () => {
  // Not plain Bowman, nor plain Topps.
  assert.equal(read('2011 Bowman Sterling Mike Trout #22'), null);
  assert.equal(read('2011 Topps Tribute Mike Trout #22'), null);
  assert.equal(read('2011 Mike Trout #22 Angels'), null);
});

test('skips titles that aren’t clearly one card', () => {
  assert.equal(read('2011 Topps Update Mike Trout Bryce Harper #US175'), null);
  assert.equal(read('2011 2012 Topps Mike Trout #US175'), null);
  assert.equal(read('2011 Topps Update Mike Trout #US175 #US200'), null);
  assert.equal(read('2011 Topps Update Mike Trout'), null);
  assert.equal(read('2011 Topps Update #US175 Trout'), null);
  assert.equal(read('2011 Topps Update Mike Trout #US175 REPRINT'), null);
  assert.equal(read('2011 Topps Update Mike Trout #US175 Auto'), null);
  assert.equal(read('2011 Topps Update Mike Trout US175 Lot of 5'), null);
});

test('doesn’t take a grade or print run for a card number', () => {
  assert.equal(read('2011 Topps Update Mike Trout PSA10 RC'), null);
  assert.equal(read('2011 Topps Update Gold Mike Trout #25/99'), null);
  assert.equal(
    read('2011 Topps Update Mike Trout US175 PSA10'),
    'Mike Trout|2011|Topps Update|US175|',
  );
});

test('doesn’t take a ranking or the year for a card number', () => {
  assert.equal(read('2011 Topps Update Mike Trout #1 Prospect'), null);
  assert.equal(
    read('2011 Topps Update Mike Trout #1 Prospect #US175'),
    'Mike Trout|2011|Topps Update|US175|',
  );
  assert.equal(read('2024 Topps Chrome Pete Crow-Armstrong #2024'), null);
});
