// Tells which sport a card is from. No Deno or network code here, so Node can
// test it (see sports.test.ts).

import { fold, hasPhrase } from '../ebay-listings/listings.ts';

/** The sports in the catalog, as the database's sports table names them. */
export type Sport = 'Baseball' | 'Football';

/** A sport the catalog doesn't have. */
export type OtherSport = 'other';

// Names used in both sports, such as Giants and Cardinals, or by teams in
// another, such as Jets and Panthers, are left out.
const footballWords = [
  'football',
  'nfl',
  '49ers',
  'bengals',
  'bills',
  'broncos',
  'buccaneers',
  'chargers',
  'chiefs',
  'colts',
  'commanders',
  'cowboys',
  'dolphins',
  'falcons',
  'jaguars',
  'packers',
  'patriots',
  'raiders',
  'ravens',
  'redskins',
  'seahawks',
  'steelers',
  'texans',
  'vikings',
];
const baseballWords = [
  'baseball',
  'mlb',
  'angels',
  'astros',
  'blue jays',
  'braves',
  'brewers',
  'cubs',
  'diamondbacks',
  'dodgers',
  'mariners',
  'marlins',
  'mets',
  'orioles',
  'padres',
  'phillies',
  'red sox',
  'rockies',
  'white sox',
  'yankees',
];
const otherWords = [
  'basketball',
  'hockey',
  'nba',
  'nhl',
  'pokemon',
  'soccer',
  'ufc',
  'wnba',
  'wwe',
];

/** The sport a title says, or null if it says none, or several. */
export function titleSport(title: string): Sport | OtherSport | null {
  const folded = fold(title);
  const has = (word: string) => hasPhrase(folded, word);
  const found: (Sport | OtherSport)[] = [];
  if (footballWords.some(has)) found.push('Football');
  if (baseballWords.some(has)) found.push('Baseball');
  if (otherWords.some(has)) found.push('other');
  return found.length === 1 ? found[0] : null;
}

/** The sport a seller picked for a listing, or null if it isn't clear. */
export function labelSport(label: string | null): Sport | OtherSport | null {
  if (label === null) return null;
  const football = /football/i.test(label);
  const baseball = /baseball/i.test(label);
  if (football && baseball) return null;
  return football ? 'Football' : baseball ? 'Baseball' : 'other';
}

/** Share of a search's listings that must be one sport to assume it. */
const nearlyAll = 0.9;

/**
 * The sport nearly all of a search's results are, from [counts] by the label
 * sellers picked. Null if they are mixed.
 */
export function mainSport(
  counts: { localizedAspectValue: string; matchCount: number }[],
): Sport | OtherSport | null {
  const totals = new Map<Sport | OtherSport | null, number>();
  let all = 0;
  for (const { localizedAspectValue, matchCount } of counts) {
    const sport = labelSport(localizedAspectValue);
    totals.set(sport, (totals.get(sport) ?? 0) + matchCount);
    all += matchCount;
  }
  for (const [sport, count] of totals) {
    if (all > 0 && count / all >= nearlyAll) return sport;
  }
  return null;
}
