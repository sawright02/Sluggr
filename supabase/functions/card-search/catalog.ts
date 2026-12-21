// Turns eBay listings into catalog cards. No Deno or network code here, so
// Node can test it (see catalog.test.ts).

import { fold } from '../ebay-listings/listings.ts';

/** The parts of an eBay item, from getItems, that describe the card. */
export type Item = {
  image?: { imageUrl?: string };
  localizedAspects?: { name: string; value: string }[];
};

/** A summary of one aspect across a search's results. */
export type AspectDistribution = {
  localizedAspectName: string;
  aspectValueDistributions?: {
    localizedAspectValue: string;
    matchCount: number;
  }[];
};

/** What a listing says its card is, tidied. */
export type ListedCard = {
  player: string;
  year: number;
  /** Without the year, as in `Topps Update`. */
  setName: string;
  number: string;
  /** Null for the base card. */
  variant: string | null;
};

/** A card that enough listings agree on. */
export type CardCandidate = ListedCard & {
  listings: number;
  /** From the first of its listings that has one. */
  imageUrl: string | null;
};

/** How many listings must agree before a card is believed. */
export const minListings = 2;

/** Query words that never narrow down a card. */
const fillerWords = new Set(['rookie', 'rc', 'card', 'base', 'baseball']);

function aspect(item: Item, name: string): string | null {
  const value = item.localizedAspects
    ?.find((a) => a.name === name)
    ?.value.trim();
  return value ? value : null;
}

/** The first year in a season such as `2011` or `2019-20`. */
export function seasonYear(season: string | null): number | null {
  const match = season?.match(/\b(18|19|20)\d\d\b/);
  return match ? Number(match[0]) : null;
}

/**
 * A set's name without its year, or a trailing "Series" that sellers add or
 * leave out: `2011 Topps Update Series` is `Topps Update`.
 */
export function bareSetName(name: string): string {
  return name
    .replace(/^\s*(18|19|20)\d\d(-\d\d)?\s+/, '')
    .replace(/\s+series\s*$/i, '')
    .replace(/\s+/g, ' ')
    .trim();
}

/** `#us-175` is `US-175`. */
export function cleanNumber(number: string): string {
  return number.replace(/^#/, '').replace(/\s+/g, '').toUpperCase();
}

/** For comparing numbers: `US-175`, `US 175` and `us175` are the same. */
function numberKey(number: string): string {
  return number.toLowerCase().replace(/[^a-z0-9]/g, '');
}

/** "MIKE TROUT" is "Mike Trout"; names already in mixed case stay. */
function tidyCase(text: string): string {
  if (text !== text.toUpperCase()) return text;
  return text.toLowerCase().replace(/(^|[\s.'-])(\p{L})/gu, (_, gap, letter) =>
    gap + letter.toUpperCase(),
  );
}

/**
 * The spelling a search's summary uses for [value], if one folds the same.
 * Summaries spell players and sets consistently, while each seller types
 * their own, as in `2011 TOPPS UPDATE` for `2011 Topps Update Series`.
 */
function canonical(
  value: string,
  name: string,
  distributions: AspectDistribution[],
  matches: (candidate: string, value: string) => boolean,
): string {
  const values =
    distributions.find((d) => d.localizedAspectName === name)
      ?.aspectValueDistributions ?? [];
  const best = values
    .filter((v) => matches(v.localizedAspectValue, value))
    .sort((a, b) => b.matchCount - a.matchCount)[0];
  return best?.localizedAspectValue ?? tidyCase(value);
}

const sameFolded = (a: string, b: string) => fold(a) === fold(b);

/**
 * Whether a summary's set name, such as `2011 Topps Update Series`, has every
 * word of the seller's, such as `TOPPS UPDATE`, and is from [year].
 */
function coversSet(year: number) {
  return (candidate: string, value: string): boolean => {
    const words = fold(candidate).split(' ');
    return (
      (seasonYear(candidate) ?? year) === year &&
      fold(value)
        .split(' ')
        .every((word) => words.includes(word))
    );
  };
}

/**
 * What one listing says its card is, or null when it leaves out the player,
 * year, set or number, is a reprint, is signed (often a different card), or
 * isn't baseball.
 */
export function listedCard(
  item: Item,
  distributions: AspectDistribution[] = [],
): ListedCard | null {
  if (aspect(item, 'Original/Licensed Reprint') === 'Licensed Reprint') {
    return null;
  }
  if (aspect(item, 'Autographed') === 'Yes') return null;
  // The catalog is baseball only for now.
  const sport = aspect(item, 'Sport');
  if (sport !== null && sport !== 'Baseball') return null;
  const player = aspect(item, 'Player/Athlete');
  const set = aspect(item, 'Set');
  const number = aspect(item, 'Card Number');
  const year = seasonYear(aspect(item, 'Season')) ?? seasonYear(set);
  if (!player || !set || !number || year === null) return null;
  // One listing for several players, as in "Trout / Harper".
  if (/[,/&]| and /i.test(player)) return null;

  const parallel = aspect(item, 'Parallel/Variety');
  const variant =
    parallel === null || /^\[?base\]?$/i.test(parallel)
      ? null
      : tidyCase(parallel);
  return {
    player: canonical(player, 'Player/Athlete', distributions, sameFolded),
    year,
    setName: bareSetName(canonical(set, 'Set', distributions, coversSet(year))),
    number: cleanNumber(number),
    variant,
  };
}

function cardKey(card: ListedCard): string {
  return [
    fold(card.player),
    card.year,
    fold(card.setName),
    numberKey(card.number),
    fold(card.variant ?? ''),
  ].join('|');
}

/** Whether every meaningful word of [query] describes [card]. */
export function matchesQuery(card: ListedCard, query: string): boolean {
  const text = ` ${fold(
    [card.player, card.year, card.setName, card.number, card.variant ?? ''].join(
      ' ',
    ),
  )} ${numberKey(card.number)} `;
  return fold(query)
    .split(' ')
    .filter((word) => word && !fillerWords.has(word))
    .every((word) => text.includes(` ${word} `));
}

/**
 * The cards that at least [minListings] listings agree on and that fit
 * [query], most listed first. Each card takes the spelling of its number
 * that most of its listings use.
 */
export function candidates(
  items: Item[],
  distributions: AspectDistribution[],
  query: string,
): CardCandidate[] {
  const groups = new Map<
    string,
    { card: ListedCard; numbers: string[]; imageUrl: string | null }
  >();
  for (const item of items) {
    const card = listedCard(item, distributions);
    if (!card) continue;
    const key = cardKey(card);
    const group = groups.get(key) ?? { card, numbers: [], imageUrl: null };
    group.numbers.push(card.number);
    group.imageUrl ??= item.image?.imageUrl ?? null;
    groups.set(key, group);
  }
  const found: CardCandidate[] = [];
  for (const { card, numbers, imageUrl } of groups.values()) {
    if (numbers.length < minListings) continue;
    if (!matchesQuery(card, query)) continue;
    found.push({
      ...card,
      number: mostCommon(numbers),
      listings: numbers.length,
      imageUrl,
    });
  }
  return found.sort((a, b) => b.listings - a.listings);
}

function mostCommon(values: string[]): string {
  const counts = new Map<string, number>();
  for (const value of values) counts.set(value, (counts.get(value) ?? 0) + 1);
  return [...counts.entries()].sort((a, b) => b[1] - a[1])[0][0];
}

/** A search that finds fewer cards than this may be too broad. */
const fewCards = 5;

/** Sets looked inside for a broad search. */
const setsToTry = 3;

/**
 * Narrower searches to try when [query] is broad, as with a player's name
 * alone: its listings are then nearly all different cards, so few agree. Each
 * adds one of the sets listed most. None if enough was [found] or the query
 * already names a year.
 */
export function narrowerQueries(
  query: string,
  found: number,
  distributions: AspectDistribution[],
): string[] {
  if (found >= fewCards || seasonYear(query) !== null) return [];
  const sets =
    distributions.find((d) => d.localizedAspectName === 'Set')
      ?.aspectValueDistributions ?? [];
  return sets
    .filter((set) => seasonYear(set.localizedAspectValue) !== null)
    .sort((a, b) => b.matchCount - a.matchCount)
    .slice(0, setsToTry)
    .map((set) => `${query} ${set.localizedAspectValue}`);
}

/** Lowercase and single-spaced, for caching searches. */
export function normalizeQuery(query: string): string {
  return fold(query);
}

/** Whether two cards are the same despite spelling, for reusing rows. */
export function sameCard(a: ListedCard, b: ListedCard): boolean {
  return cardKey(a) === cardKey(b);
}
