// Run with: node --test supabase/functions/sold-prices/
import assert from 'node:assert/strict';
import { test } from 'node:test';

import type { Card } from '../ebay-listings/listings.ts';
import {
  type Sale,
  matchesSale,
  saleGrade,
  salesQuery,
  searchWindows,
  soldPrice,
} from './sales.ts';

function card(
  year: number,
  setName: string,
  player: string,
  number: string,
  variant: string | null = null,
): Card {
  return { year, setName, player, number, variant };
}

const pca = 'Pete Crow-Armstrong';
const best = card(2024, "Bowman's Best", pca, '17');
const chrome = card(2024, 'Bowman Chrome', pca, '45');
const night = card(2024, 'Topps Cosmic Chrome', pca, 'STN-6', 'Stars In The Night');
const p5 = card(2026, 'Topps Chrome', 'Mike Trout', 'P-5', 'Chrome');
const foil = card(2011, 'Topps Update', 'Mike Trout', 'US175', 'Missing Foil');
const lava = card(
  2025, 'Bowman Draft Chrome Prospect Autographs', 'Josiah Hartshorn',
  'CPA-JHA', 'Aqua Lava',
);
const ayers = card(2026, 'Bcp', 'Owen Ayers', 'CPA-OA', '1st Bowman Auto');
const stripes = card(
  2022, 'Panini USA Baseball Stars & Stripes', 'Josiah Hartshorn', 'ADP1-JH',
);

function sale(title: string, price: number | null, more: Partial<Sale> = {}): Sale {
  return {
    id: `${title} ${price}`,
    platform: 'eBay',
    title,
    sale_date: '2026-12-20',
    price,
    currency: 'USD',
    price_confirmed: true,
    ...more,
  };
}

// Titles are from The Card API's sales on 2026-12-29, or written like them.

test('matches the ways sellers name a card', () => {
  for (const title of [
    'Topps 2024 Bowman\'s Best Pete Crow-Armstrong RC Rookie Base #17 Chicago Cubs',
    'PETE CROW-ARMSTRONG 2024 BOWMAN BEST ROOKIE CARD #17 CHICAGO CUBS NL MVP',
    '2024 Bowmans Best Pete Crow-Armstrong 17',
  ]) assert.ok(matchesSale(title, best), title);
  assert.ok(matchesSale('2024 Topps Bowman Chrome Pete Crow-Armstrong Chicago Cubs #45 RC Base', chrome));
  assert.ok(matchesSale('2024 Topps Cosmic Chrome | Stars in the Night Pete Crow-Armstrong #STN-6 RC SSP', night));
  assert.ok(matchesSale('2026 Topps Chrome Mike Trout Perspectives #P-5 Angels', p5));
  assert.ok(matchesSale('2011 Topps Update Series Mike Trout #US175 Missing Foil Rookie Angels', foil));
  assert.ok(matchesSale('2022 Panini USA Stars and Stripes Josiah Hartshorn #ADP1-JH', stripes) === true);
});

test('leaves out other parallels, sets and numbers', () => {
  assert.ok(!matchesSale('2026 TOPPS CHROME LOGOFRACTOR EDITION PERSPECTIVES #P-5 MIKE TROUT 20/75 PSA 10', p5));
  assert.ok(!matchesSale('2026 Topps Chrome Mike Trout Perspectives #P-5 20/75', p5));
  assert.ok(!matchesSale('2026 Topps Chrome Mike Trout Perspectives Refractor #P-5 Angels', p5));
  assert.ok(!matchesSale('2026 Topps Chrome Update Mike Trout #P-5', p5));
  assert.ok(!matchesSale("2024 Bowman's Best #17 Pete Crow-Armstrong RC Refractor", best));
  assert.ok(!matchesSale('Topps 2024 Bowman Chrome ROY-45 Pete Crow-Armstrong Cubs RC', chrome));
  assert.ok(!matchesSale('Pete Crow-Armstrong 2024 Bowman Chrome Rookie', chrome));
  assert.ok(!matchesSale('2011 Topps Update Mike Trout US175 Missing Foil Lot of 2', foil));
  assert.ok(!matchesSale('2011 Topps Update Mike Trout US175 Gold', foil));
});

test('doesn’t take a team, award or label for a parallel', () => {
  const red = card(2024, 'Topps Chrome', 'Rafael Devers', '50');
  assert.ok(matchesSale('2024 Topps Chrome Rafael Devers #50 Red Sox Silver Slugger', red));
  const green = card(1994, 'Topps', 'Shawn Green', '237');
  assert.ok(matchesSale('1994 Topps Shawn Green #237 Blue Jays', green));
});

test('matches signed cards only to signed copies', () => {
  for (const title of [
    'JOSIAH HARTSHORN 2025 BOWMAN CHROME DRAFT AQUA LAVA 1ST AUTO /199 #CPA-JHA Q1725',
    '2025 Bowman Draft Josiah Hartshorn Aqua Lava Auto 199/199 BOOKEND Cubbies',
    '2025 Bowman Draft - Chrome Prospect Autographs Josiah Hartshorn Aqua Lava Refractor /199',
  ]) assert.ok(matchesSale(title, lava), title);
  assert.ok(!matchesSale('2025 Bowman Draft Josiah Hartshorn Auto Blue Refractor /150', lava));
  assert.ok(!matchesSale('2025 Bowman Draft Josiah Hartshorn Aqua Lava /199', lava));

  assert.ok(matchesSale('2026 Bowman Chrome Prospect Autographs Owen Ayers 1st Rookie AUTO Cubs', ayers));
  assert.ok(!matchesSale('2026 Bowman Chrome Owen Ayers Auto Autograph Refractor 1st Prospect #/499 Cubs', ayers));
  assert.ok(!matchesSale('OWEN AYERS 2026 BOWMAN CHROME YELLOW 1ST AUTO /75 #CPA-OA CUBS', ayers));
  assert.ok(!matchesSale('2026 Bowman Sterling Owen Ayers Auto', ayers));
  assert.ok(!matchesSale('2026 Bowman Owen Ayers Auto #BPA-OA', ayers));

  // An unsigned card never takes a signed copy's price.
  assert.ok(!matchesSale('2022 Panini USA Baseball Stars & Stripes Josiah Hartshorn Auto ADP1-JH', stripes));
});

test('reads grades', () => {
  const at = (title: string, more: Partial<Sale> = {}) => saleGrade(sale(title, 1, more));
  assert.equal(at('Trout', { grader: 'PSA', grade: '10' }), 'psa-10');
  assert.equal(at('Trout', { grader: 'CGC', grade: 'Auth' }), null);
  assert.equal(at('Trout', { grader: 'PSA', grade: '8', has_grade_qualifier: true }), null);
  assert.equal(at('Trout rookie'), 'raw');
  // Not an ordinary ungraded copy, so not an ungraded price.
  assert.equal(at('Trout US175 Missing Foil RC Angels GEM MINT 10'), null);
  assert.equal(at('Trout PSA 10?'), 'psa-10');
});

test('takes the middle confirmed price at the grade', () => {
  const title = '2024 Bowman Chrome Pete Crow-Armstrong RC #45';
  assert.deepEqual(
    soldPrice(
      [
        sale(title, 4, { sale_date: '2026-12-01' }),
        sale(title, 5),
        sale(title, 9),
        sale(title, 5), // The same sale twice.
        sale(title, 50, { grader: 'PSA', grade: '10' }),
        sale(title, 900, { price_confirmed: false }),
        sale(title, null),
        sale(title, 800, { currency: 'JPY' }),
        sale(title, 700, { platform: 'Goldin' }),
        sale('2024 Bowman Chrome Pete Crow-Armstrong RC Gold #45', 600),
      ],
      chrome,
      'raw',
    ),
    { price_cents: 500, sales: 3, since: '2026-12-01' },
  );
  assert.equal(soldPrice([sale(title, 5)], chrome, 'psa-9'), null);
});

test('counts only the newest 25 sales', () => {
  const title = '2024 Bowman Chrome Pete Crow-Armstrong RC #45';
  const sales = Array.from({ length: 40 }, (_, i) =>
    sale(title, i < 25 ? 10 : 1, {
      id: String(i),
      sale_date: i < 25 ? '2026-12-20' : '2026-11-01',
    }),
  );
  assert.deepEqual(soldPrice(sales, chrome, 'raw'), {
    price_cents: 1000,
    sales: 25,
    since: '2026-12-20',
  });
});

test('looks for older sales without repeating the recent ones', () => {
  assert.deepEqual(searchWindows(new Date('2026-12-29T10:37:00Z')), [
    { date_from: '2026-09-30' },
    { date_from: '2026-07-02', date_to: '2026-09-29' },
  ]);
});

test('searches for what tells the card apart', () => {
  assert.equal(
    salesQuery(best),
    'armstrong 2024 bowman best 17 -(lot,reprint,refractor,gold,green,purple,orange)',
  );
  assert.equal(
    salesQuery(p5),
    'trout 2026 topps chrome "p-5" -(lot,reprint,refractor,gold,green,purple,orange)',
  );
  assert.match(salesQuery(lava), /^hartshorn 2025 aqua lava \(auto,.*\) -\(lot,reprint\)$/);
});

test('keeps football inserts and parallels apart', () => {
  const mahomes = 'Patrick Mahomes II';
  const base = card(2025, 'Donruss', mahomes, '8');
  assert.ok(matchesSale('2025 Panini Donruss Football Patrick Mahomes #8 Chiefs', base));
  assert.ok(!matchesSale('2025 Donruss Patrick Mahomes Downtown #8', base));
  assert.ok(!matchesSale('2025 Donruss Patrick Mahomes Press Proof #8', base));
  const downtown = card(2023, 'Panini Donruss', mahomes, 'D-6', 'Downtown');
  assert.ok(matchesSale('2023 Donruss Downtown Patrick Mahomes II #D6 PSA 10', downtown));
  assert.ok(!matchesSale('2023 Donruss Optic Downtown Patrick Mahomes #D-6', downtown));
  // As sold, from The Card API on 2026-12-30.
  const big = card(2025, 'Donruss', mahomes, '8', 'Downtown');
  assert.ok(matchesSale('Patrick Mahomes II 2025 Panini Donruss Downtown! #8 Kansas City Chiefs PSA 10', big));
  assert.ok(!matchesSale('2025 Panini Donruss Downtown! Oversized Insert #8 Patrick Mahomes II Chiefs #8', big));
  assert.ok(!matchesSale('2025 Panini Donruss Optic Patrick Mahomes II Downtown #8 Chiefs SSP Case Hit', big));
  const dart = card(2025, 'Donruss', 'Jaxson Dart', '400');
  assert.ok(matchesSale('Jaxson Dart 2025 Panini Donruss - Rated Rookie #400 (RC)', dart));
  assert.ok(!matchesSale('2025 PANINI DONRUSS FOOTBALL COMPLETE 400 CARD BASE SET JAXSON DART ROOKIE', dart));
  assert.ok(!matchesSale('2025 Donruss #400 Jaxson Dart Optic Rated Rookies Preview Pink', dart));
  const kings = card(2025, 'Donruss', mahomes, '3', 'Gridiron Kings');
  assert.ok(matchesSale('2025 Donruss Patrick Mahomes Gridiron Kings #3', kings));
  assert.ok(!matchesSale('2025 Donruss Patrick Mahomes Gridiron Kings Canvas Gold #3', kings));
  const rookies = card(2025, 'Donruss', 'Jaxson Dart', '2', 'The Rookies');
  assert.ok(matchesSale('2025 Donruss The Rookies Jaxson Dart #2 Giants', rookies));
  assert.ok(!matchesSale('2023 Donruss Super Bowl Downtown Patrick Mahomes #D-6', downtown));
});

test('counts Silver and Silver Prizm sales alike', () => {
  const burrow = card(2020, 'Panini Prizm', 'Joe Burrow', '307', 'Silver Prizm');
  assert.ok(matchesSale('2020 Prizm Joe Burrow Silver #307 PSA 10', burrow));
  assert.ok(!matchesSale('2020 Panini Prizm Joe Burrow #307', burrow));
  assert.ok(!matchesSale('2020 Panini Prizm Joe Burrow #307 Lazer Prizm', burrow));
});
