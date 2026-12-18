// Turns eBay search results into listings for one card. No Deno or network
// code here, so Node can test it (see listings.test.ts).

/** eBay's "Trading Card Singles" category, under Sports Trading Cards. */
export const tradingCardSinglesCategory = '261328';

/** eBay's condition id for graded trading cards. */
const gradedConditionId = '2750';

/** eBay's condition id for ungraded trading cards. */
const ungradedConditionId = '4000';

export type Card = {
  player: string;
  year: number;
  number: string;
  variant: string | null;
  setName: string;
};

/** A subset of eBay's ItemSummary. */
export type ItemSummary = {
  title?: string;
  price?: { value?: string; currency?: string };
  conditionId?: string;
  itemWebUrl?: string;
  itemAffiliateWebUrl?: string;
  image?: { imageUrl?: string };
};

export type Listing = {
  title: string;
  /** A grade key, as in the database's grade_key domain. */
  grade: string;
  price_cents: number;
  url: string;
  image_url: string | null;
};

/** Lowercase, without accents or punctuation, single-spaced. */
export function fold(text: string): string {
  return text
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9.]+/g, ' ')
    // Keep dots only inside numbers such as 9.5.
    .replace(/(?<![0-9])\.|\.(?![0-9])/g, ' ')
    .replace(/ +/g, ' ')
    .trim();
}

/** For example `2011 Topps Update Mike Trout US175 Gold`. */
export function searchQuery(card: Card): string {
  return [card.year, card.setName, card.player, card.number, card.variant]
    .filter((part) => part !== null && part !== '')
    .join(' ');
}

const graders: Record<string, string> = {
  psa: 'psa',
  bgs: 'bgs',
  beckett: 'bgs',
  sgc: 'sgc',
  cgc: 'cgc',
};

// "PSA 10", "PSA GEM MT 10", "BGS 9.5", "Beckett Mint 9".
const gradePattern =
  /\b(psa|bgs|beckett|sgc|cgc)\s+(?:(?:gem|mint|mt|nm|near|pristine|black|label)\s+)*(10|[1-9](?:\.5)?)(?![0-9.])/;

/**
 * The grade key for a listing, or null when it can't be told. Trusts eBay's
 * condition over the title, since ungraded listings often name a grade they
 * hope for ("PSA 10 candidate").
 */
export function gradeOf(title: string, conditionId?: string): string | null {
  if (conditionId === ungradedConditionId) return 'raw';
  const match = gradePattern.exec(fold(title));
  if (!match) return conditionId === gradedConditionId ? null : 'raw';
  const grader = graders[match[1]];
  const score = match[2];
  if (grader === 'psa' && score === '9.5') return null;
  return `${grader}-${score}`;
}

/** Whole US cents, or null if the price isn't in dollars. */
export function priceCents(
  price: ItemSummary['price'],
): number | null {
  if (price?.currency !== 'USD' || !price.value) return null;
  const dollars = Number(price.value);
  return Number.isFinite(dollars) && dollars >= 0
    ? Math.round(dollars * 100)
    : null;
}

// Words that mark a different card than the base one, or more than one card.
const notBaseCard = [
  'gold',
  'refractor',
  'parallel',
  'variation',
  'printing plate',
  'sparkle',
  'rainbow',
  'foil',
];
const notOneRealCard = ['lot', 'reprint', 'custom', 'digital', 'rp', 'facsimile'];

function hasPhrase(folded: string, phrase: string): boolean {
  return ` ${folded} `.includes(` ${phrase} `);
}

/** The player's surname, skipping suffixes such as Jr. */
function surname(player: string): string {
  const words = fold(player).split(' ');
  const suffixes = new Set(['jr', 'sr', 'ii', 'iii', 'iv']);
  while (words.length > 1 && suffixes.has(words[words.length - 1])) {
    words.pop();
  }
  return words[words.length - 1];
}

/** Whether a listing title looks like this exact card. */
export function matchesCard(title: string, card: Card): boolean {
  const folded = fold(title);
  if (!hasPhrase(folded, surname(card.player))) return false;
  if (notOneRealCard.some((word) => hasPhrase(folded, word))) return false;
  if (card.variant) {
    return fold(card.variant)
      .split(' ')
      .every((word) => hasPhrase(folded, word));
  }
  return !notBaseCard.some((word) => hasPhrase(folded, word));
}

/** The listings that are this card, with a grade and a US price. */
export function toListings(items: ItemSummary[], card: Card): Listing[] {
  const listings: Listing[] = [];
  for (const item of items) {
    const title = item.title ?? '';
    const url = item.itemAffiliateWebUrl ?? item.itemWebUrl;
    const grade = gradeOf(title, item.conditionId);
    const cents = priceCents(item.price);
    if (!url || grade === null || cents === null) continue;
    if (!matchesCard(title, card)) continue;
    listings.push({
      title,
      grade,
      price_cents: cents,
      url,
      image_url: item.image?.imageUrl ?? null,
    });
  }
  return listings;
}
