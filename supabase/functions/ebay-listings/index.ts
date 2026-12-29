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

import { lookUpCard } from '../_shared/card_prices.ts';
import { EbayError, EbayNotSetUp } from '../_shared/ebay.ts';
import type { Card, Listing } from './listings.ts';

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
      // A card has one set, though the client's types say a list.
      setName: (row.card_sets as unknown as { name: string }).name,
    };

    try {
      const { listings } = await lookUpCard(ctx.supabaseAdmin, cardId, card);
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
