// Run with: node --test supabase/functions/ebay-listings/
import assert from 'node:assert/strict';
import { test } from 'node:test';

import {
  type Card,
  askingPrices,
  cardPhoto,
  fold,
  gradeOf,
  matchesCard,
  priceCents,
  searchQuery,
  toListings,
} from './listings.ts';

const trout: Card = {
  player: 'Mike Trout',
  year: 2011,
  number: 'US175',
  variant: null,
  setName: 'Topps Update',
};
const troutGold: Card = { ...trout, variant: 'Gold' };
const acuna: Card = {
  player: 'Ronald Acuña Jr.',
  year: 2018,
  number: 'US250',
  variant: null,
  setName: 'Topps Update',
};

test('folds accents, case and punctuation but keeps half grades', () => {
  assert.equal(fold('Ronald ACUÑA Jr. #US250 BGS 9.5!'), 'ronald acuna jr us250 bgs 9.5');
});

test('builds a search query from the card', () => {
  assert.equal(searchQuery(trout), '2011 Topps Update Mike Trout US175');
  assert.equal(searchQuery(troutGold), '2011 Topps Update Mike Trout US175 Gold');
});

test('reads grades from titles', () => {
  assert.equal(gradeOf('2011 Topps Update Mike Trout PSA 10 GEM MINT'), 'psa-10');
  assert.equal(gradeOf('Trout RC PSA GEM MT 10', '2750'), 'psa-10');
  assert.equal(gradeOf('Mike Trout BGS 9.5 Gem Mint', '2750'), 'bgs-9.5');
  assert.equal(gradeOf('Trout Beckett 9 Mint'), 'bgs-9');
  assert.equal(gradeOf('Trout rookie SGC 8.5'), 'sgc-8.5');
  assert.equal(gradeOf('Mike Trout US175 rookie card'), 'raw');
});

test('trusts eBay condition over hopeful titles', () => {
  assert.equal(gradeOf('Trout rookie PSA 10 candidate?', '4000'), 'raw');
  // Graded, but the title doesn't say how.
  assert.equal(gradeOf('Mike Trout rookie slabbed', '2750'), null);
  // PSA doesn't award 9.5.
  assert.equal(gradeOf('Trout PSA 9.5'), null);
  // A serial number is not a grade.
  assert.equal(gradeOf('Trout Gold /2011 PSA 9', '2750'), 'psa-9');
});

test('converts US prices to cents', () => {
  assert.equal(priceCents({ value: '199.99', currency: 'USD' }), 19999);
  assert.equal(priceCents({ value: '5', currency: 'USD' }), 500);
  assert.equal(priceCents({ value: '10.00', currency: 'GBP' }), null);
  assert.equal(priceCents(undefined), null);
});

test('matches only the right card', () => {
  assert.ok(matchesCard('2011 Topps Update #US175 Mike Trout RC', trout));
  assert.ok(!matchesCard('2011 Topps Update #US175 Mike Trout Gold /2011', trout));
  assert.ok(matchesCard('2011 Topps Update US175 Mike Trout GOLD /2011', troutGold));
  assert.ok(!matchesCard('2011 Topps Update Mike Trout RC', troutGold));
  assert.ok(!matchesCard('Lot of 5 2011 Topps Update Mike Trout', trout));
  assert.ok(!matchesCard('2011 Topps Update Mike Trout RP reprint', trout));
  assert.ok(!matchesCard('2011 Topps Update Bryce Harper', trout));
  assert.ok(matchesCard('2018 Topps Update Ronald Acuna Jr. RC #US250', acuna));
});

test('drops the wrong cards seen for the 2011 Trout', () => {
  // Real listings from the card's page on 2026-12-18.
  assert.ok(!matchesCard(
    '2020 Topps Project 2020 - 2011 Topps Update Mike Trout #51 Ben Baller #US175',
    trout,
  ));
  assert.ok(!matchesCard(
    '2011 Topps Update #US175 Mike Trout Diamond Anniversary Authentic Diamonds',
    trout,
  ));
  assert.ok(!matchesCard(
    'Topps 2011 Bowman Draft Picks & Prospects Mike Trout RC #101 Angels Mint',
    trout,
  ));
  assert.ok(matchesCard(
    'Topps 2011 Update Series Mike Trout Rookie Base #US175 Los Angeles Angels',
    trout,
  ));
  assert.ok(matchesCard('Mike Trout Topps 2011 Update Series US175 Rookie Card', trout));
});

test('drops signed copies, whose grade may be the autograph’s', () => {
  const griffey: Card = {
    player: 'Ken Griffey Jr.',
    year: 1989,
    number: '1',
    variant: null,
    setName: 'Upper Deck',
  };
  // A real listing from the card's page on 2026-12-21.
  assert.ok(!matchesCard(
    '1989 Upper Deck Star Rookie #1 Ken Griffey Jr RC Authentic PSA 10 Auto GEM MINT',
    griffey,
  ));
  assert.ok(!matchesCard('1989 Upper Deck #1 Ken Griffey Jr. SIGNED', griffey));
  assert.ok(matchesCard('1989 Upper Deck #1 Ken Griffey Jr. PSA 10', griffey));
});

test('needs the year, set and card number', () => {
  assert.ok(matchesCard('2011 Topps Update Mike Trout US-175 RC', trout));
  assert.ok(matchesCard('2011 Topps Update Mike Trout US 175 RC', trout));
  assert.ok(!matchesCard('2011 Topps Update Mike Trout RC', trout));
  assert.ok(!matchesCard('2011 Topps Update Mike Trout US1750', trout));
  assert.ok(!matchesCard('2012 Topps Update Mike Trout US175', trout));
  assert.ok(!matchesCard('2011 Topps Mike Trout US175', trout));
});

test('builds listings from eBay results, skipping unusable ones', () => {
  const listings = toListings(
    [
      {
        title: '2011 Topps Update Mike Trout #US175 PSA 10',
        price: { value: '1500.00', currency: 'USD' },
        conditionId: '2750',
        itemWebUrl: 'https://www.ebay.com/itm/1',
        image: { imageUrl: 'https://i.ebayimg.com/1.jpg' },
      },
      {
        title: '2011 Topps Update Mike Trout #US175 RC',
        price: { value: '210.50', currency: 'USD' },
        conditionId: '4000',
        itemWebUrl: 'https://www.ebay.com/itm/2',
        itemAffiliateWebUrl: 'https://www.ebay.com/itm/2?aff',
      },
      // Wrong card, no price, no link, unreadable grade.
      { title: '2011 Topps Update Mike Trout Gold', price: { value: '900', currency: 'USD' }, itemWebUrl: 'x' },
      { title: '2011 Topps Update Mike Trout', itemWebUrl: 'x' },
      { title: '2011 Topps Update Mike Trout', price: { value: '9', currency: 'USD' } },
      { title: 'Mike Trout slab', conditionId: '2750', price: { value: '9', currency: 'USD' }, itemWebUrl: 'x' },
    ],
    trout,
  );
  assert.deepEqual(listings, [
    {
      title: '2011 Topps Update Mike Trout #US175 PSA 10',
      grade: 'psa-10',
      price_cents: 150000,
      url: 'https://www.ebay.com/itm/1',
      image_url: 'https://i.ebayimg.com/1.jpg',
    },
    {
      title: '2011 Topps Update Mike Trout #US175 RC',
      grade: 'raw',
      price_cents: 21050,
      url: 'https://www.ebay.com/itm/2?aff',
      image_url: null,
    },
  ]);
});

test('takes the median asking price at each grade', () => {
  const listing = (grade: string, price_cents: number) => ({
    title: 'Trout',
    grade,
    price_cents,
    url: 'https://www.ebay.com/itm/1',
    image_url: null,
  });
  assert.deepEqual(
    askingPrices([
      // One wild price barely moves a median.
      listing('raw', 999900),
      listing('raw', 30000),
      listing('raw', 32500),
      listing('psa-10', 100001),
      listing('psa-10', 90000),
    ]),
    [
      { grade: 'raw', price_cents: 32500, listings: 3 },
      { grade: 'psa-10', price_cents: 95001, listings: 2 },
    ],
  );
  assert.deepEqual(askingPrices([]), []);
});

test('picks a photo and keeps it while its listing is up', () => {
  const photo = (grade: string, image_url: string | null) => ({
    title: '',
    grade,
    price_cents: 1,
    url: '',
    image_url,
  });
  const listings = [
    photo('psa-10', 'slab'),
    photo('raw', null),
    photo('raw', 'raw1'),
    photo('raw', 'raw2'),
  ];
  assert.equal(cardPhoto(listings, null), 'raw1');
  assert.equal(cardPhoto(listings, 'raw2'), 'raw2');
  assert.equal(cardPhoto(listings, 'ended'), 'raw1');
  assert.equal(cardPhoto(listings.slice(0, 2), null), 'slab');
  assert.equal(cardPhoto([], 'ended'), 'ended');
  assert.equal(cardPhoto([], null), null);
});

test('matches sets named like a parallel, such as Topps Chrome', () => {
  const chrome: Card = {
    player: 'Pete Crow-Armstrong',
    year: 2024,
    number: '16',
    variant: null,
    setName: 'Topps Chrome',
  };
  const title = '2024 Topps Chrome Pete Crow-Armstrong #16 RC';
  assert.ok(matchesCard(title, chrome));
  assert.ok(!matchesCard(`${title} Gold Refractor`, chrome));
  assert.ok(!matchesCard(title, { ...chrome, setName: 'Topps' }));
});

test('keeps Panini’s base cards, parallels and inserts apart', () => {
  const card = (setName: string, number: string, variant: string | null = null) => ({
    player: 'Patrick Mahomes II', year: 2025, setName, number, variant,
  });
  const base = card('Donruss', '8');
  assert.ok(matchesCard('2025 Panini Donruss Patrick Mahomes #8 Chiefs', base));
  assert.ok(!matchesCard('2025 Donruss Patrick Mahomes Downtown! #8 PSA 10', base));
  assert.ok(!matchesCard('2025 Donruss Optic Patrick Mahomes #8', base));
  assert.ok(!matchesCard('2025 Donruss Patrick Mahomes #8 Red Press Proof', base));

  const downtown = card('Panini Donruss', '8', 'Downtown');
  assert.ok(matchesCard('2025 Donruss Patrick Mahomes DOWNTOWN #8 SSP', downtown));
  assert.ok(!matchesCard('2025 Donruss Patrick Mahomes #8', downtown));
  assert.ok(!matchesCard('2025 Donruss Optic Patrick Mahomes Downtown #8', downtown));

  const blue = card('Donruss Optic', '273', 'Blue');
  assert.ok(matchesCard('2025 Donruss Optic Mahomes #273 Blue Prizm', blue));
  assert.ok(!matchesCard('2025 Donruss Optic Mahomes #273 Blue Hyper', blue));
  const silver = card('Panini Prizm', '16', 'Prizm');
  assert.ok(matchesCard('2025 Prizm Mahomes #16 Silver Prizm', silver));
});

test('leaves words sellers drop out of the search', () => {
  assert.equal(
    searchQuery({
      player: 'Patrick Mahomes II', year: 2023, setName: 'Panini Donruss',
      number: 'D-6', variant: 'Downtown',
    }),
    '2023 Donruss Patrick Mahomes D-6 Downtown',
  );
});

test('doesn’t need Prizm after a parallel’s name', () => {
  const blue = {
    player: 'Joe Burrow', year: 2020, setName: 'Donruss Optic', number: '151',
    variant: 'Blue Prizm',
  };
  assert.ok(matchesCard('2020 Donruss Optic Joe Burrow #151 Blue', blue));
  assert.ok(matchesCard('2020 Donruss Optic Joe Burrow #151 Blue Prizm', blue));
  assert.ok(!matchesCard('2020 Donruss Optic Joe Burrow #151', blue));
  assert.ok(!matchesCard('2020 Donruss Optic Joe Burrow #151 Blue Scope', blue));
  const mosaic = {
    player: 'Joe Burrow', year: 2021, setName: 'Panini Mosaic', number: '47',
    variant: 'Mosaic Prizm',
  };
  assert.ok(!matchesCard('2021 Panini Mosaic Joe Burrow #47', mosaic));
});
