// Live eBay listings for one catalog card, for signed-in users.
//
// POST { "card_id": "<uuid>" } -> { "listings": Listing[] }
//
// Needs the EBAY_CLIENT_ID and EBAY_CLIENT_SECRET secrets. The card is looked
// up here rather than taken from the request, so callers can only search for
// catalog cards.
//
// Each lookup also saves the day's typical asking price at each grade to
// asking_prices, which is how price history builds up.

import { withSupabase } from 'npm:@supabase/server@1';

import { EbayError, EbayNotSetUp, searchItems } from '../_shared/ebay.ts';
import {
  type Card,
  type ItemSummary,
  type Listing,
  askingPrices,
  searchQuery,
  toListings,
} from './listings.ts';

const uuidPattern =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** Results per card, kept briefly to spare eBay's daily call limit. */
const cache = new Map<string, { listings: Listing[]; expiresAt: number }>();
const cacheMillis = 15 * 60 * 1000;

function error(status: number, message: string): Response {
  return Response.json({ error: message }, { status });
}

export default {
  fetch: withSupabase({ auth: 'user' }, async (request, ctx) => {
    if (request.method !== 'POST') return error(405, 'Use POST.');

    const body = await request.json().catch(() => null);
    const cardId = body?.card_id;
    if (typeof cardId !== 'string' || !uuidPattern.test(cardId)) {
      return error(400, 'Send a card_id.');
    }

    const cached = cache.get(cardId);
    if (cached && cached.expiresAt > Date.now()) {
      return Response.json({ listings: cached.listings });
    }

    // Row-level security lets signed-in users read the catalog.
    const { data: row, error: dbError } = await ctx.supabase
      .from('cards')
      .select('player, year, number, variant, card_sets(name)')
      .eq('id', cardId)
      .maybeSingle();
    if (dbError) return error(500, 'Could not read the catalog.');
    if (!row) return error(404, 'No such card.');

    const card: Card = {
      player: row.player,
      year: row.year,
      number: row.number,
      variant: row.variant,
      setName: row.card_sets.name,
    };

    try {
      const body = await searchItems(searchQuery(card), {
        filter: 'buyingOptions:{FIXED_PRICE}',
        limit: '100',
      });
      const items = (body.itemSummaries as ItemSummary[] | undefined) ?? [];
      const listings = toListings(items, card);
      const prices = askingPrices(listings);
      if (prices.length > 0) {
        const date = new Date().toISOString().slice(0, 10);
        const { error: saveError } = await ctx.supabaseAdmin
          .from('asking_prices')
          .upsert(prices.map((p) => ({ card_id: cardId, date, ...p })));
        // The listings are still worth showing.
        if (saveError) {
          console.error('Could not save prices:', saveError.message);
        }
      }
      cache.set(cardId, { listings, expiresAt: Date.now() + cacheMillis });
      return Response.json({ listings });
    } catch (e) {
      if (e instanceof EbayNotSetUp) {
        return error(503, 'eBay is not set up yet.');
      }
      if (e instanceof EbayError) {
        console.error(e.message);
        return error(502, 'eBay is not responding.');
      }
      throw e;
    }
  }),
};
