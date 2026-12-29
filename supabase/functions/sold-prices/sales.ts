// Finds the sales of one card at one grade, and what it typically sold for.
// No Deno or network code here, so Node can test it (see sales.test.ts).

import {
  printRun,
  setWords,
  teams,
  variantWords,
} from '../card-search/titles.ts';
import {
  type Card,
  fold,
  gradeOf,
  hasPhrase,
  notOneRealCard,
  signedWords,
  surname,
} from '../ebay-listings/listings.ts';

/** A subset of The Card API's sale. */
export type Sale = {
  id: string;
  platform: string;
  title: string;
  /** YYYY-MM-DD. */
  sale_date: string;
  price: number | null;
  currency: string;
  /** Whether [price] is known to be what the buyer paid. */
  price_confirmed: boolean;
  grader?: string | null;
  grade?: string | null;
  has_grade_qualifier?: boolean | null;
};

export type SoldPrice = {
  price_cents: number;
  /** How many sales it is based on. */
  sales: number;
  /** The date of the oldest of them. */
  since: string;
};

/** How far back sales count. */
export const recentDays = 90;

/**
 * How far back to look for a card that hasn't sold in [recentDays]. The Card
 * API's Plus plan goes back no further.
 */
export const olderDays = 180;

/** YYYY-MM-DD, in UTC, [days] before [now]. */
export function daysBefore(now: Date, days: number): string {
  return new Date(now.getTime() - days * 24 * 60 * 60 * 1000)
    .toISOString()
    .slice(0, 10);
}

/** The dates to search, in order, until one has sales of the card. */
export function searchWindows(
  now: Date,
): { date_from: string; date_to?: string }[] {
  return [
    { date_from: daysBefore(now, recentDays) },
    // Only what the first search didn't cover.
    {
      date_from: daysBefore(now, olderDays),
      date_to: daysBefore(now, recentDays + 1),
    },
  ];
}

/** Only the newest sales count, so the price keeps up with the market. */
const newestSales = 25;

/** Sales read per card and grade, out of the plan's daily allowance. */
export const salesRead = 100;

const autographs = [...signedWords, 'autographs', 'autos', 'signatures'];

/** Say nothing about which signed card it is. */
const signedFillers = [
  ...autographs,
  '1st',
  'bowman',
  'chrome',
  'draft',
  'prospect',
  'prospects',
  'rookie',
];

/** Set names that are also everyday words in titles. */
const vagueSetWords = ['now', 'score', 'select', 'sp', 'topps'];

/** Phrases with a parallel's color in them that don't mark a parallel. */
const notParallels =
  /\b(black label|gold label|gold glove|silver slugger|white whale)\b/g;

/** As [fold], but "Bowman's Best" and "Bowmans Best" are "bowman best". */
function simplify(text: string): string {
  return fold(text.replace(/['’]s\b/gi, '').replace(/\bbowmans\b/gi, 'bowman'));
}

type Wanted = { signed: boolean; set: string[]; variant: string[] };

/** The words that tell [card] apart. */
function wanted(card: Card): Wanted {
  const words = (text: string) => simplify(text).split(' ').filter(Boolean);
  const all = [...words(card.setName), ...words(card.variant ?? '')];
  const signed =
    all.some((word) => autographs.includes(word)) || /^CPA/i.test(card.number);
  const set = words(card.setName).filter((word) => word !== 'baseball');
  return {
    signed,
    set,
    // Topps Chrome's "Chrome" parallel is its base card.
    variant: words(card.variant ?? '').filter(
      (word) =>
        !set.includes(word) &&
        !['and', 'in', 'of', 'the'].includes(word) &&
        !(signed && signedFillers.includes(word)),
    ),
  };
}

/** What to search The Card API for. */
export function salesQuery(card: Card): string {
  const { signed, set, variant } = wanted(card);
  const name = surname(card.player);
  const number = card.number.toLowerCase();
  const words = signed
    ? // Sellers often leave out the number and most of the set's name.
      [name, card.year, ...variant, `(${autographs.join(',')})`]
    : [
        name,
        card.year,
        ...set,
        ...variant,
        number.includes('-') ? `"${number}"` : number,
      ];
  // Leaves room in the results for the card itself.
  const others =
    variant.length > 0
      ? ['lot', 'reprint']
      : ['lot', 'reprint', 'refractor', 'gold', 'green', 'purple', 'orange'];
  const unwanted = others.filter((word) => ![...set, name].includes(word));
  return `${words.join(' ')} -(${unwanted.join(',')})`;
}

/** Whether [title] has the card's number, and not as part of another. */
function hasNumber(title: string, number: string): boolean {
  const parts = number.toLowerCase().match(/[a-z]+|[0-9]+/g);
  if (!parts) return false;
  return new RegExp(
    `(?<![a-z0-9/]|[a-z0-9]-)${parts.join('[ -]?')}(?![a-z0-9/]|-[a-z0-9])`,
  ).test(title.toLowerCase());
}

/**
 * Whether a sale's title looks like exactly this card. Stricter than matching
 * listings: any other set or parallel rules it out, and so does a print run
 * such as 20/75 when the card has no parallel.
 */
export function matchesSale(title: string, card: Card): boolean {
  const { signed, set, variant } = wanted(card);
  const folded = simplify(title);
  const has = (word: string) => hasPhrase(folded, word);
  if (!has(surname(card.player)) || !has(String(card.year))) return false;
  if (notOneRealCard.some(has) || has('lots')) return false;
  if (autographs.some(has) !== signed) return false;
  if (!variant.every(has)) return false;
  if (!signed && !set.every(has)) return false;
  // A signed card's number is often left out, but another one rules it out.
  if (!hasNumber(title, card.number)) {
    if (!signed || /#\s*[a-z]{2,5}-[a-z0-9]+/i.test(title)) return false;
  }
  if (variant.length === 0 && printRun.test(title)) return false;

  // Without the player and team, whose names can hold these words too.
  const player = simplify(card.player).split(' ');
  const rest = folded
    .replace(teams, ' ')
    .replace(notParallels, ' ')
    .split(' ')
    .filter((word) => word && !player.includes(word))
    .join(' ');
  const expected = [
    ...set,
    ...variant,
    ...vagueSetWords,
    ...(signed ? ['bowman', 'chrome', 'draft'] : []),
    // Sellers add these to parallels that have a name of their own.
    ...(variant.length > 0 ? ['refractor', 'ssp'] : []),
  ];
  return ![...setWords, ...variantWords].some(
    (word) => hasPhrase(rest, word) && !expected.includes(word),
  );
}

/** The sale's grade key, or null when it can't be told. */
export function saleGrade(sale: Sale): string | null {
  if (sale.has_grade_qualifier) return null;
  if (sale.grader || sale.grade) {
    const key = `${sale.grader}-${sale.grade}`.toLowerCase();
    return /^(psa|bgs|sgc|cgc)-(10|[1-9](\.5)?)$/.test(key) ? key : null;
  }
  const grade = gradeOf(sale.title);
  // Graded by someone, or hoping to be.
  return grade === 'raw' && /\bgem (mint|mt) ?10\b/i.test(sale.title)
    ? null
    : grade;
}

/** What [card] typically sold for at [grade], or null if it didn't sell. */
export function soldPrice(
  sales: Sale[],
  card: Card,
  grade: string,
): SoldPrice | null {
  const seen = new Set<string>();
  const counted = sales
    .filter(
      (sale) =>
        sale.price_confirmed &&
        sale.price !== null &&
        sale.price > 0 &&
        sale.currency === 'USD' &&
        // Goldin's prices leave out the fee buyers pay on top.
        sale.platform !== 'Goldin' &&
        saleGrade(sale) === grade &&
        matchesSale(sale.title, card) &&
        !seen.has(sale.id) &&
        seen.add(sale.id),
    )
    .sort((a, b) => b.sale_date.localeCompare(a.sale_date))
    .slice(0, newestSales);
  if (counted.length === 0) return null;
  const cents = counted
    .map((sale) => Math.round(sale.price! * 100))
    .sort((a, b) => a - b);
  const middle = Math.floor(cents.length / 2);
  return {
    price_cents:
      cents.length % 2 === 1
        ? cents[middle]
        : Math.round((cents[middle - 1] + cents[middle]) / 2),
    sales: counted.length,
    since: counted[counted.length - 1].sale_date,
  };
}
