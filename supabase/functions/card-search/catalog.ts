// Turns eBay listings into catalog cards. No Deno or network code here, so
// Node can test it (see catalog.test.ts).

import { fold, hasPhrase, isPanini, plainVariant } from '../ebay-listings/listings.ts';
import { insertNames, notOneRealCard } from '../ebay-listings/words.ts';
import { type Sport, labelSport, mainSport, titleSport } from './sports.ts';

/** The parts of an eBay item, from getItems, that describe the card. */
export type Item = {
  title?: string;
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

/** What tells a card apart. */
export type CardName = {
  player: string;
  year: number;
  /** Without the year, as in `Topps Update`. */
  setName: string;
  number: string;
  /** Null for the base card. */
  variant: string | null;
};

/** What a listing says its card is, tidied. */
export type ListedCard = CardName & { sport: Sport };

/** A card that enough listings agree on. */
export type CardCandidate = ListedCard & {
  listings: number;
  /** From the first of its listings that has one. */
  imageUrl: string | null;
};

/** One listing's card, and its photo. */
export type Listed = { card: ListedCard; imageUrl: string | null };

/** Query words that never narrow down a card. */
const fillerWords = new Set([
  'rookie',
  'rc',
  'card',
  'cards',
  'base',
  'baseball',
  'football',
  'graded',
  'ungraded',
  'raw',
  'gem',
  'mint',
  'slab',
]);

/** What a search's results say for one aspect, and how many say it. */
export function aspectValues(
  distributions: AspectDistribution[],
  name: string,
): { localizedAspectValue: string; matchCount: number }[] {
  return distributions
    .filter((d) => d.localizedAspectName === name)
    .flatMap((d) => d.aspectValueDistributions ?? []);
}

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
 * A set's name without its year, or a trailing "Series" or sport that
 * sellers add or leave out: `2011 Topps Update Series` is `Topps Update`.
 */
export function bareSetName(name: string): string {
  return name
    .replace(/^\s*(18|19|20)\d\d(-\d\d)?\s+/, '')
    .replace(/(\s+(series|baseball|football))+\s*$/i, '')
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

/** Whether what a seller put as the parallel only means the base card. */
export function isBase(parallel: string): boolean {
  return /^\[?(base( set| card)?|rookie( card)?|rc|single|none|no|n\/a)\]?$/i.test(
    parallel.trim(),
  );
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
 * isn't from a sport in the catalog.
 */
export function listedCard(
  item: Item,
  distributions: AspectDistribution[] = [],
): ListedCard | null {
  if (aspect(item, 'Original/Licensed Reprint') === 'Licensed Reprint') {
    return null;
  }
  if (aspect(item, 'Autographed') === 'Yes') return null;
  // Lots, reprints and the like, which prices leave out too.
  const title = fold(item.title ?? '');
  if (notOneRealCard.some((word) => hasPhrase(title, word))) return null;
  const sport =
    labelSport(aspect(item, 'Sport')) ??
    titleSport(item.title ?? '') ??
    mainSport(aspectValues(distributions, 'Sport'));
  if (sport === null || sport === 'other') return null;
  const player = aspect(item, 'Player/Athlete');
  const set = aspect(item, 'Set');
  const number = aspect(item, 'Card Number');
  const year = seasonYear(aspect(item, 'Season')) ?? seasonYear(set);
  if (!player || !set || !number || year === null) return null;
  // Only the maker. The title may say which of its sets.
  if (fold(bareSetName(set)) === 'panini') return null;
  // One listing for several players, as in "Trout / Harper".
  if (/[,/&]| and /i.test(player)) return null;

  // The year typed as the number.
  if (cleanNumber(number) === String(year)) return null;

  const parallel = aspect(item, 'Parallel/Variety')
    ?.replace(/\s*[([]base[)\]]\s*$/i, '');
  const variant = !parallel || isBase(parallel) ? null : tidyCase(parallel);
  const insert = insertOf(fold(`${aspect(item, 'Insert Set') ?? ''} ${title}`));
  return withoutRepeats({
    sport,
    player: canonical(player, 'Player/Athlete', distributions, sameFolded),
    year,
    setName: bareSetName(canonical(set, 'Set', distributions, coversSet(year))),
    number: cleanNumber(number),
    variant: withInsert(insert, variant),
  });
}

/** The insert named in [folded], or null. The longest, if several fit. */
function insertOf(folded: string): string | null {
  const named = insertNames.filter((name) => hasPhrase(folded, fold(name)));
  return named.sort((a, b) => b.length - a.length)[0] ?? null;
}

/** The insert, then its parallel if any: `Downtown`, or `Downtown Gold`. */
function withInsert(
  insert: string | null,
  parallel: string | null,
): string | null {
  if (insert === null || parallel === null) return insert ?? parallel;
  if (fold(parallel) === fold(insert)) return insert;
  if (hasPhrase(fold(parallel), fold(insert))) return parallel;
  return `${insert} ${parallel}`;
}

/** Drops a parallel that is only a word of the set's, as in Topps Chrome. */
export function withoutRepeats<T extends CardName>(card: T): T {
  const repeats =
    card.variant !== null && hasPhrase(fold(card.setName), fold(card.variant));
  return repeats ? { ...card, variant: null } : card;
}

/**
 * The same for the same card, however it is spelled. A number such as BDC-21
 * belongs to one set, so what sellers call the set doesn't matter: Bowman
 * Chrome, or Bowman Draft with a "Chrome" parallel. `27` could be from any.
 * Donruss and Panini Donruss are one set, by one maker, and its Silver is
 * also its Silver Prizm. A number with letters, such as PB-1, already says which
 * insert it is, and not every seller names it; a plain #8 could be any.
 */
export function cardKey(card: CardName): string {
  const number = numberKey(card.number);
  const distinctive = number.length >= 4 && /[a-z]/.test(number);
  let variant = fold(plainVariant(card) ?? '');
  const insert = /[a-z]/.test(number) ? insertOf(variant) : null;
  if (insert !== null) {
    variant = ` ${variant} `.replace(` ${fold(insert)} `, ' ').trim();
  }
  return [
    fold(card.player),
    card.year,
    distinctive ? '' : fold(card.setName).replace(/^panini (?=.)/, ''),
    number,
    distinctive
      ? variant.split(' ').filter((word) => word !== 'chrome').join(' ')
      : variant,
  ].join('|');
}

/** The words of [query] that say something about a card. */
function meaningfulWords(query: string): string[] {
  return fold(query)
    .split(' ')
    .filter((word) => word && !fillerWords.has(word));
}

function cardWords(card: CardName): string[] {
  return [
    ...fold(
      [card.player, card.year, card.setName, card.number, card.variant ?? '']
        .join(' '),
    ).split(' '),
    numberKey(card.number),
    // Even if this listing left it out.
    ...(isPanini(card) ? ['panini'] : []),
  ];
}

/** Whether every meaningful word of [query] describes [card]. */
export function matchesQuery(card: CardName, query: string): boolean {
  const words = new Set(cardWords(card));
  return meaningfulWords(query).every((word) => words.has(word));
}

/** Whether one letter added, dropped or changed, or two swapped, makes [b]. */
function nearlySame(a: string, b: string): boolean {
  if (a === b) return true;
  // Short words and numbers are too easily something else.
  if (a.length < 4 || b.length < 4 || /[0-9]/.test(a + b)) return false;
  if (Math.abs(a.length - b.length) > 1) return false;
  let i = 0;
  while (i < a.length && a[i] === b[i]) i++;
  const [restA, restB] = [a.slice(i), b.slice(i)];
  return (
    restA.slice(1) === restB.slice(1) ||
    restA.slice(1) === restB ||
    restA === restB.slice(1) ||
    (restA[0] === restB[1] &&
      restA[1] === restB[0] &&
      restA.slice(2) === restB.slice(2))
  );
}

/**
 * How well [card] fits [query] when nothing fits exactly: the share of its
 * words that describe the card, allowing for typos. Zero if under half do, or
 * if some don't and none is the player's name, since the card then has little
 * to do with the query.
 */
export function closeness(card: CardName, query: string): number {
  const words = meaningfulWords(query);
  if (words.length === 0) return 0;
  const describes = (text: string[]) => (word: string) =>
    text.some((other) => nearlySame(word, other));
  const fitting = words.filter(describes(cardWords(card))).length;
  const named = words.some(describes(fold(card.player).split(' ')));
  if (fitting < words.length && !named) return 0;
  const share = fitting / words.length;
  return share < 0.5 ? 0 : share;
}

/** Cards that fit [query] exactly or, only if none do, those that come close. */
export function bestMatches<T>(
  all: T[],
  query: string,
  cardOf: (value: T) => CardName,
): { matches: T[]; close: boolean } {
  const exact = all.filter((value) => matchesQuery(cardOf(value), query));
  if (exact.length > 0) return { matches: exact, close: false };
  const near = all
    .map((value) => ({ value, score: closeness(cardOf(value), query) }))
    .filter(({ score }) => score > 0)
    .sort((a, b) => b.score - a.score);
  return { matches: near.map(({ value }) => value), close: near.length > 0 };
}

/** What each listing with enough of its details filled in says it is. */
export function detailedCards(
  items: Item[],
  distributions: AspectDistribution[],
): Listed[] {
  return items.flatMap((item) => {
    const card = listedCard(item, distributions);
    return card ? [{ card, imageUrl: item.image?.imageUrl ?? null }] : [];
  });
}

/** Set names without the series, which sellers often leave out. */
function withoutSeries(setName: string): string {
  return setName.replace(/\s+series\s+(1|2|one|two)$/i, '');
}

/**
 * The cards listed, most listed first. Each takes the spelling that most of
 * its listings use.
 */
export function candidates(listed: Listed[]): CardCandidate[] {
  // `Topps` #27 is the `Topps Series 1` #27 that others are more exact about.
  const fuller = new Map<string, string>();
  for (const { card } of listed) {
    const short = withoutSeries(card.setName);
    if (short !== card.setName) {
      fuller.set(cardKey({ ...card, setName: short }), card.setName);
    }
  }
  const groups = new Map<
    string,
    { cards: ListedCard[]; imageUrl: string | null }
  >();
  for (const { card: read, imageUrl } of listed) {
    const setName = fuller.get(cardKey(read)) ?? read.setName;
    const card = { ...read, setName };
    const key = cardKey(card);
    const group = groups.get(key) ?? { cards: [], imageUrl: null };
    group.cards.push(card);
    group.imageUrl ??= imageUrl;
    groups.set(key, group);
  }
  return [...groups.values()]
    .map(({ cards, imageUrl }) => ({
      ...mostCommon(cards),
      listings: cards.length,
      imageUrl,
    }))
    .sort((a, b) => b.listings - a.listings);
}

/**
 * The set and parallel named together most, with the number and sport given
 * most. Those that name the insert, if any do, over those that leave it out.
 */
function mostCommon(all: ListedCard[]): ListedCard {
  const named = all.filter((card) => insertOf(fold(card.variant ?? '')));
  const cards = named.length > 0 ? named : all;
  const best = <T>(values: T[], keyOf: (value: T) => string): T => {
    const counts = new Map<string, number>();
    for (const value of values) {
      counts.set(keyOf(value), (counts.get(keyOf(value)) ?? 0) + 1);
    }
    return values.reduce((a, b) =>
      counts.get(keyOf(b))! > counts.get(keyOf(a))! ? b : a,
    );
  };
  const card = best(cards, (c) => `${fold(c.setName)}|${fold(c.variant ?? '')}`);
  const { number } = best(cards, (c) => c.number);
  const { sport } = best(cards, (c) => c.sport);
  return { ...card, number, sport };
}

/** A search that finds fewer cards than this may be too broad. */
const fewCards = 20;

/** Sets looked inside for a broad search. */
const setsToTry = 5;

/**
 * Narrower searches to try when [query] is broad, as with a player's name
 * alone, whose listings may be thousands of different cards. Each adds one of
 * the sets listed most. None if enough was [found] or the query already names
 * a year.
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

// "PSA 10", "BGS 9.5", "PSA gem mint 10", "SGC".
const gradeWords =
  /\b(psa|bgs|beckett|sgc|cgc)\b(\s+(gem|mint|mt|nm|pristine)\b)*(\s+(10|[1-9](\.5)?)(?![\d.]))?/g;

/**
 * Lowercase and single-spaced, for caching searches. Leaves out grades, which
 * a card's page has prices for: they don't say which card it is.
 */
export function normalizeQuery(query: string): string {
  return fold(query).replace(gradeWords, ' ').replace(/\s+/g, ' ').trim();
}

/** Whether two cards are the same despite spelling, for reusing rows. */
export function sameCard(a: CardName, b: CardName): boolean {
  return cardKey(a) === cardKey(b);
}
