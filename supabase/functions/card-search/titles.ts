// Reads which card a listing is for from its title alone. A search returns up
// to 200 titles in one eBay call, while the details sellers fill in cost a
// call per listing. No Deno or network code here, so Node can test it (see
// titles.test.ts).

import {
  fold,
  hasPhrase,
} from '../ebay-listings/listings.ts';
import {
  insertNames,
  notOneRealCard,
  printRun,
  setWords,
  signedWords,
  teams,
  variantWords,
} from '../ebay-listings/words.ts';
import {
  type AspectDistribution,
  type ListedCard,
  aspectValues,
  bareSetName,
  cleanNumber,
  isBase,
  seasonYear,
  withoutRepeats,
} from './catalog.ts';
import { type OtherSport, type Sport, mainSport, titleSport } from './sports.ts';

/** Names to look for in titles, as eBay or the catalog spells them. */
export type KnownNames = {
  players: string[];
  /** Starting with their year, if eBay gives one. */
  sets: string[];
  variants: string[];
  /** Of the cards already read, by player. */
  playerSports: Map<string, Sport>;
  /** Of nearly every result, or null if they are mixed. */
  sport: Sport | OtherSport | null;
};

const commonSets = [
  'Allen & Ginter',
  'Bowman',
  'Bowman Chrome',
  "Bowman's Best",
  'Bowman Draft',
  'Bowman Platinum',
  'Donruss',
  'Donruss Optic',
  'Fleer',
  'Fleer Ultra',
  'Leaf',
  'Panini Absolute',
  'Panini Contenders',
  'Panini Mosaic',
  'Panini Phoenix',
  'Panini Prestige',
  'Panini Prizm',
  'Panini Select',
  'Score',
  'Stadium Club',
  'Topps',
  'Topps Chrome',
  'Topps Chrome Update',
  'Topps Finest',
  'Topps Gallery',
  'Topps Heritage',
  'Topps Holiday',
  'Topps Now',
  'Topps Series 1',
  'Topps Series 2',
  'Topps Traded',
  'Topps Update',
  'Upper Deck',
];

const commonVariants = [
  'Blue Refractor',
  'Gold',
  'Gold Refractor',
  'Purple Refractor',
  'Rainbow Foil',
  'Refractor',
  ...insertNames,
];

/** Words for listings of several cards, or none in particular. */
const notOneCard = [
  ...notOneRealCard,
  'box',
  'break',
  'choose',
  'lots',
  'pick',
];

// "#US175", "#BCP-108", "#279", "# AC-MM"; not a print run, "#25/99".
const hashNumber =
  /#\s*([a-z]{0,5}-?\d{1,4}[a-z]{0,2}(?:-[a-z0-9]{1,4})?|[a-z0-9]{1,5}-[a-z]{1,4})(?![a-z0-9/-])/gi;
// "US175" or "BCP-108" without the "#".
const bareNumber = /(?<![a-z0-9#/-])([a-z]{1,5})-?\d{1,4}(?![a-z0-9/-])/gi;
const notNumberPrefixes = new Set([
  'bgs', 'cgc', 'gem', 'hr', 'mint', 'mt', 'nm', 'no', 'pop', 'psa', 'rc',
  'ser', 'series', 'sgc', 'sp', 'v', 'x',
]);
function distinct(values: string[]): string[] {
  return [...new Set(values)];
}

/** What a search's summary and already-read listings call things. */
export function knownNames(
  distributions: AspectDistribution[],
  read: ListedCard[] = [],
): KnownNames {
  const values = (name: string) =>
    aspectValues(distributions, name).map((v) => v.localizedAspectValue);
  const playerSports = new Map<string, Sport>();
  const mixed = new Set<string>();
  for (const { player, sport } of read) {
    const name = fold(player);
    if ((playerSports.get(name) ?? sport) !== sport) mixed.add(name);
    playerSports.set(name, sport);
  }
  // Two players can share a name.
  for (const name of mixed) playerSports.delete(name);
  const sports = distinct(read.map((card) => card.sport));
  return {
    playerSports,
    sport:
      mainSport(aspectValues(distributions, 'Sport')) ??
      (sports.length === 1 ? (sports[0] as Sport) : null),
    players: distinct([
      ...values('Player/Athlete'),
      ...read.map((card) => card.player),
    ]),
    sets: distinct([
      ...values('Set'),
      ...read.map((card) => `${card.year} ${card.setName}`),
      ...commonSets,
    ]),
    variants: distinct([
      ...values('Parallel/Variety')
        .map((v) => v.replace(/\s*[([]base[)\]]\s*$/i, ''))
        .filter((v) => v !== '' && !isBase(v)),
      ...read.flatMap((card) => (card.variant ? [card.variant] : [])),
      ...commonVariants,
    ]),
  };
}

/** The most specific of [names] in [folded], or null if there is none. */
function longestIn(folded: string, names: string[]): string | null {
  let best: string | null = null;
  for (const name of names) {
    const phrase = fold(name);
    if (!phrase || !hasPhrase(folded, phrase)) continue;
    if (best === null || phrase.length > fold(best).length) best = name;
  }
  return best;
}

/** The one player named, or null if there is none or several. */
function onlyPlayer(folded: string, players: string[]): string | null {
  const bare = (name: string) => fold(name).replace(/ (jr|sr|ii|iii|iv)$/, '');
  const found = new Map<string, string>();
  for (const name of players) {
    const phrase = bare(name);
    // One word alone, such as a surname, could be anyone.
    if (!phrase.includes(' ') || !hasPhrase(folded, phrase)) continue;
    const known = found.get(phrase);
    // "Ken Griffey Jr." over "Ken Griffey".
    if (!known || name.length > known.length) found.set(phrase, name);
  }
  return found.size === 1 ? [...found.values()][0] : null;
}

/** The one card number named, or null if there is none or several. */
function onlyNumber(title: string): string | null {
  // "#1 Prospect" is praise, not a number.
  title = title.replace(
    /#\s*\d+\s+(overall|pick|prospect|rated|ranked|draft pick)\b/gi,
    ' ',
  );
  const hashed = distinct(
    [...title.matchAll(hashNumber)].map((m) => cleanNumber(m[1])),
  );
  if (hashed.length > 0) return hashed.length === 1 ? hashed[0] : null;
  const bare = distinct(
    [...title.matchAll(bareNumber)]
      .filter((m) => !notNumberPrefixes.has(m[1].toLowerCase()))
      .map((m) => cleanNumber(m[0])),
  );
  return bare.length === 1 ? bare[0] : null;
}

/**
 * The card a listing's title names, or null unless it clearly names one
 * player, year, set and number, any parallel is one that's known, and its
 * sport can be told.
 */
export function titleCard(title: string, known: KnownNames): ListedCard | null {
  const folded = fold(title);
  const has = (word: string) => hasPhrase(folded, word);
  if (notOneCard.some(has) || signedWords.some(has)) return null;

  const years = distinct(title.match(/(?<![\w#/-])(?:18|19|20)\d\d(?!\d)/g) ?? []);
  if (years.length !== 1) return null;
  const year = Number(years[0]);
  const player = onlyPlayer(folded, known.players);
  const number = onlyNumber(title);
  if (player === null || number === null || number === years[0]) return null;

  const sport =
    titleSport(title) ??
    known.playerSports.get(fold(player)) ??
    known.sport;
  if (sport === null || sport === 'other') return null;

  const sets = known.sets
    .filter((set) => (seasonYear(set) ?? year) === year)
    .map(bareSetName)
    // Only the maker, not a set.
    .filter((set) => fold(set) !== 'panini');
  const setName = longestIn(folded, sets);
  if (setName === null) return null;
  const inSet = (word: string) => hasPhrase(fold(setName), word);

  // Without the player, set and team, whose names can hold these words too.
  const rest = ` ${folded} `
    .replace(` ${fold(setName)} `, ' ')
    .replace(` ${fold(player)} `, ' ')
    .replace(teams, ' ');
  const variant = longestIn(rest.replace(/ +/g, ' ').trim(), known.variants);
  const inVariant = (word: string) =>
    variant !== null && hasPhrase(fold(variant), word);
  // Inserts are often short prints, which says nothing more about them.
  const isInsert = insertNames.some((name) => name === variant);
  const extra = (word: string) =>
    hasPhrase(rest, word) &&
    !inSet(word) &&
    !inVariant(word) &&
    !(isInsert && word === 'ssp');
  if (setWords.some(extra) || variantWords.some(extra)) return null;
  if (variant === null && printRun.test(title)) return null;

  return withoutRepeats({ sport, player, year, setName, number, variant });
}
