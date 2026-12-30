// Turns eBay search results into listings for one card. No Deno or network
// code here, so Node can test it (see listings.test.ts).

import {
  notBaseCard,
  notOneRealCard,
  notParallels,
  setWords,
  signedWords,
  teams,
  vagueSetWords,
  variantWords,
} from './words.ts';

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

/**
 * The words of a set's name that sellers' titles have too. Many leave out
 * Panini, the maker, and the sport.
 */
export function neededSetWords(setName: string): string[] {
  const words = fold(setName).split(' ');
  const needed = words.filter(
    (word) => !['panini', 'baseball', 'football'].includes(word),
  );
  return needed.length > 0 ? needed : words;
}

/**
 * For example `2011 Topps Update Mike Trout US175 Gold`. Leaves out words
 * that eBay would need in every title but sellers often drop.
 */
export function searchQuery(card: Card): string {
  const set = card.setName.replace(/^panini\s+(?=\S)/i, '');
  const player = card.player.replace(/\s+(ii|iii|iv)$/i, '');
  return [card.year, set, player, card.number, plainVariant(card)]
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

export function hasPhrase(folded: string, phrase: string): boolean {
  return ` ${folded} `.includes(` ${phrase} `);
}

/** The player's surname, skipping suffixes such as Jr. */
export function surname(player: string): string {
  const words = fold(player).split(' ');
  const suffixes = new Set(['jr', 'sr', 'ii', 'iii', 'iv']);
  while (words.length > 1 && suffixes.has(words[words.length - 1])) {
    words.pop();
  }
  return words[words.length - 1];
}

/**
 * Whether [folded] names card [number], allowing a space or hyphen between
 * its letters and digits, as in "US175", "US 175" and "US-175".
 */
function hasCardNumber(folded: string, number: string): boolean {
  const parts = fold(number).replace(/ /g, '').match(/[a-z]+|[0-9]+/g);
  if (!parts) return false;
  const pattern = parts.join(' ?');
  return new RegExp(`(?<![a-z0-9])${pattern}(?![a-z0-9])`).test(folded);
}

/** Sets of Panini's, who took over Donruss and Score in 2009. */
const paniniSets =
  /\b(panini|absolute|certified|chronicles|contenders|donruss|mosaic|optic|phoenix|prestige|prizm|score|select)\b/;

export function isPanini(card: { setName: string; year: number }): boolean {
  return card.year >= 2009 && paniniSets.test(fold(card.setName));
}

/**
 * The card's parallel without the "Prizm" that only some sellers end Panini's
 * with: `Silver Prizm` is `Silver`. Kept where it is all that tells the
 * parallel from the base card, as in Mosaic's `Mosaic Prizm`.
 */
export function plainVariant(card: {
  setName: string;
  year: number;
  variant: string | null;
}): string | null {
  if (card.variant === null || !isPanini(card)) return card.variant;
  const plain = card.variant.replace(/\s+prizms?$/i, '');
  const set = fold(card.setName).split(' ');
  return fold(plain).split(' ').every((word) => set.includes(word))
    ? card.variant
    : plain;
}

/** Words that sellers add to Panini's [variant] without changing it. */
export function paniniSynonyms(variant: string[]): string[] {
  if (variant.length === 0) return [];
  // The plain "Prizm" of a set is also its Silver, or Holo in Optic.
  const plain =
    variant.some((word) => ['holo', 'silver'].includes(word)) ||
    variant.join(' ') === 'prizm';
  return ['prizm', 'ssp', ...(plain ? ['holo', 'silver'] : [])];
}

/** Say nothing alone about which card it is. */
export const smallWords = ['and', 'in', 'of', 'the'];

/**
 * Whether [folded], a title, has a word for a set, parallel or insert that
 * isn't among [expected]. Leaves out the [player] and team, whose names can
 * hold these words too.
 */
export function namesAnother(
  folded: string,
  player: string[],
  expected: string[],
): boolean {
  const rest = folded
    .replace(teams, ' ')
    .replace(notParallels, ' ')
    .split(' ')
    .filter((word) => word && !player.includes(word))
    .join(' ');
  return [...setWords, ...variantWords].some(
    (phrase) =>
      hasPhrase(rest, phrase) &&
      !phrase
        .split(' ')
        .every((word) => smallWords.includes(word) || expected.includes(word)),
  );
}

/**
 * Whether a listing title looks like this exact card: the player's surname,
 * the year, every word of the set's name and the card number, and nothing
 * that marks a different version. Titles that leave any of these out are
 * dropped, since a wrong price misleads more than a missing one.
 */
export function matchesCard(title: string, card: Card): boolean {
  const folded = fold(title);
  if (!hasPhrase(folded, surname(card.player))) return false;
  if (!hasPhrase(folded, String(card.year))) return false;
  const setNeeded = neededSetWords(card.setName);
  if (!setNeeded.every((word) => hasPhrase(folded, word))) return false;
  if (!hasCardNumber(folded, card.number)) return false;
  if (notOneRealCard.some((word) => hasPhrase(folded, word))) return false;
  if (signedWords.some((word) => hasPhrase(folded, word))) return false;
  // Panini numbers its base cards, parallels and inserts alike.
  const plain = plainVariant(card);
  if (isPanini(card)) {
    const variant = fold(plain ?? '').split(' ').filter(Boolean);
    const expected = [
      ...fold(card.setName).split(' '),
      ...variant,
      ...paniniSynonyms(variant),
      ...vagueSetWords,
    ];
    if (namesAnother(folded, fold(card.player).split(' '), expected)) {
      return false;
    }
  }
  if (plain) {
    return fold(plain)
      .split(' ')
      .every((word) => hasPhrase(folded, word));
  }
  // Words in the set's own name, as in Topps Chrome, don't mark a parallel.
  const set = fold(card.setName);
  return !notBaseCard.some(
    (word) => hasPhrase(folded, word) && !hasPhrase(set, word),
  );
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

/**
 * The photo to show for a card. Keeps [current] while its listing is still up,
 * so the photo doesn't change daily; otherwise takes the best match's photo,
 * preferring ungraded copies, which aren't in slabs. Keeps [current] too if
 * no listing has a photo.
 */
export function cardPhoto(
  listings: Listing[],
  current: string | null,
): string | null {
  const withPhoto = listings.filter((l) => l.image_url !== null);
  if (withPhoto.some((l) => l.image_url === current)) return current;
  const best = withPhoto.find((l) => l.grade === 'raw') ?? withPhoto[0];
  return best?.image_url ?? current;
}

/** A grade's typical asking price: the median of its listings. */
export type AskingPrice = {
  grade: string;
  price_cents: number;
  listings: number;
};

/** The median asking price at each grade. */
export function askingPrices(listings: Listing[]): AskingPrice[] {
  const byGrade = new Map<string, number[]>();
  for (const { grade, price_cents } of listings) {
    byGrade.set(grade, [...(byGrade.get(grade) ?? []), price_cents]);
  }
  return [...byGrade].map(([grade, prices]) => {
    prices.sort((a, b) => a - b);
    const middle = Math.floor(prices.length / 2);
    const median =
      prices.length % 2 === 1
        ? prices[middle]
        : Math.round((prices[middle - 1] + prices[middle]) / 2);
    return { grade, price_cents: median, listings: prices.length };
  });
}
