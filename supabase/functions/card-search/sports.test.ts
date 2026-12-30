// Run with: node --test supabase/functions/card-search/
import assert from 'node:assert/strict';
import { test } from 'node:test';

import { labelSport, mainSport, titleSport } from './sports.ts';

test('reads the sport from a title', () => {
  assert.equal(titleSport('Patrick Mahomes Kansas City Chiefs'), 'Football');
  assert.equal(titleSport('Shohei Ohtani Los Angeles DODGERS'), 'Baseball');
  assert.equal(titleSport('LeBron James NBA'), 'other');
  // Teams in both sports, or none.
  assert.equal(titleSport('Kyler Murray Cardinals'), null);
  assert.equal(titleSport('Jaxson Dart Giants RC'), null);
  assert.equal(titleSport('Bo Jackson Raiders Football / MLB Baseball'), null);
});

test('reads the sport a seller picked', () => {
  assert.equal(labelSport('Football'), 'Football');
  assert.equal(labelSport('Ice Hockey'), 'other');
  assert.equal(labelSport('Baseball, Football'), null);
  assert.equal(labelSport(null), null);
});

test('assumes a search’s sport only if nearly all of it agrees', () => {
  const counts = (football: number, baseball: number) => [
    { localizedAspectValue: 'Football', matchCount: football },
    { localizedAspectValue: 'Baseball', matchCount: baseball },
  ];
  assert.equal(mainSport(counts(95, 5)), 'Football');
  assert.equal(mainSport(counts(60, 40)), null);
  assert.equal(mainSport([]), null);
});
