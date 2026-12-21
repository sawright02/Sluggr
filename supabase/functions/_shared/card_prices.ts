// Looks up a card's eBay listings and saves the day's typical asking prices.

import type { SupabaseClient } from 'npm:@supabase/supabase-js@2';

import {
  type Card,
  type ItemSummary,
  type Listing,
  askingPrices,
  searchQuery,
  toListings,
} from '../ebay-listings/listings.ts';
import { searchItems } from './ebay.ts';

/**
 * The card's current listings. Also saves the median price at each grade to
 * asking_prices; [saved] is false if that failed. Costs one eBay call. [db]
 * needs the service role.
 */
export async function lookUpCard(
  db: SupabaseClient,
  cardId: string,
  card: Card,
): Promise<{ listings: Listing[]; saved: boolean }> {
  const body = await searchItems(searchQuery(card), {
    filter: 'buyingOptions:{FIXED_PRICE}',
    limit: '100',
  });
  const items = (body.itemSummaries as ItemSummary[] | undefined) ?? [];
  const listings = toListings(items, card);
  const prices = askingPrices(listings);
  if (prices.length === 0) return { listings, saved: true };

  const date = new Date().toISOString().slice(0, 10);
  const { error } = await db
    .from('asking_prices')
    .upsert(prices.map((p) => ({ card_id: cardId, date, ...p })));
  if (error) console.error('Could not save prices:', error.message);
  return { listings, saved: !error };
}
