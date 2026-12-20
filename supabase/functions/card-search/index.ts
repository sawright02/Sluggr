// Searches the card catalog, growing it from eBay listings, for signed-in
// users.
//
// POST { "query": "trout 2011 topps update" }
//   -> { "cards": [{ "card": Card, "set": CardSet }] }
//
// A query not searched in the last week is looked up on eBay: one search for
// listings and a summary of their item specifics, then each listing's full
// details, one call apiece. Listings that agree on a card's player, year,
// set, number and parallel become catalog cards. The cards found are kept
// with the query, so searching it again costs eBay nothing.

import { withSupabase } from 'npm:@supabase/server@1';
import type { SupabaseClient } from 'npm:@supabase/supabase-js@2';

import {
  EbayError,
  EbayNotSetUp,
  getItems,
  searchItems,
} from '../_shared/ebay.ts';
import {
  type AspectDistribution,
  type CardCandidate,
  type Item,
  candidates,
  normalizeQuery,
  sameCard,
} from './catalog.ts';

/**
 * Listings read per new query, each one eBay call. eBay allows 5,000 calls a
 * day, so this allows about 230 new queries a day.
 */
const listingsRead = 20;

/** Cards returned at most. */
const maxCards = 20;

/** How long a query's results stand before eBay is asked again. */
const searchFreshMillis = 7 * 24 * 60 * 60 * 1000;

const cardColumns = 'id, set_id, player, year, number, variant';
const setColumns = 'id, sport_id, name';

type CardRow = {
  id: string;
  set_id: string;
  player: string;
  year: number;
  number: string;
  variant: string | null;
};
type SetRow = { id: string; sport_id: string; name: string };

function error(status: number, message: string): Response {
  return Response.json({ error: message }, { status });
}

/** The query's cards, in the order given, as the app reads them. */
async function entries(db: SupabaseClient, cardIds: string[]) {
  if (cardIds.length === 0) return [];
  const { data, error: dbError } = await db
    .from('cards')
    .select(`${cardColumns}, card_sets(${setColumns})`)
    .in('id', cardIds);
  if (dbError) throw dbError;
  const byId = new Map(
    (data as (CardRow & { card_sets: SetRow })[]).map((row) => [row.id, row]),
  );
  return cardIds.flatMap((id) => {
    const row = byId.get(id);
    if (!row) return [];
    const { card_sets: set, ...card } = row;
    return [{ card, set }];
  });
}

/** The set's id, adding it if it's new. Names match ignoring case. */
async function setId(
  db: SupabaseClient,
  sportId: string,
  name: string,
): Promise<string> {
  const { data: found, error: findError } = await db
    .from('card_sets')
    .select('id, name')
    .eq('sport_id', sportId);
  if (findError) throw findError;
  const existing = (found as { id: string; name: string }[]).find(
    (set) => set.name.toLowerCase() === name.toLowerCase(),
  );
  if (existing) return existing.id;
  const { data, error: insertError } = await db
    .from('card_sets')
    .upsert({ sport_id: sportId, name }, { onConflict: 'sport_id,name' })
    .select('id')
    .single();
  if (insertError) throw insertError;
  return data.id;
}

/** The card's id, reusing a row that is the same card spelled differently. */
async function cardId(
  db: SupabaseClient,
  sportId: string,
  candidate: CardCandidate,
): Promise<string> {
  const set = await setId(db, sportId, candidate.setName);
  const { data: rows, error: findError } = await db
    .from('cards')
    .select(cardColumns)
    .eq('set_id', set)
    .eq('year', candidate.year);
  if (findError) throw findError;
  const existing = (rows as CardRow[]).find((row) =>
    sameCard({ ...row, setName: candidate.setName }, candidate),
  );
  if (existing) return existing.id;
  const { data, error: insertError } = await db
    .from('cards')
    .insert({
      set_id: set,
      player: candidate.player,
      year: candidate.year,
      number: candidate.number,
      variant: candidate.variant,
    })
    .select('id')
    .single();
  if (insertError) throw insertError;
  return data.id;
}

/** Cards for [query] from eBay, saved to the catalog, best first. */
async function searchEbay(
  db: SupabaseClient,
  query: string,
): Promise<string[]> {
  const body = await searchItems(query, {
    fieldgroups: 'ASPECT_REFINEMENTS,MATCHING_ITEMS',
    limit: String(listingsRead),
  });
  const ids = ((body.itemSummaries as { itemId?: string }[] | undefined) ?? [])
    .flatMap((summary) => (summary.itemId ? [summary.itemId] : []))
    .slice(0, listingsRead);
  const items = (await getItems(ids)) as Item[];
  const refinement = body.refinement as
    | { aspectDistributions?: AspectDistribution[] }
    | undefined;
  const found = candidates(
    items,
    refinement?.aspectDistributions ?? [],
    query,
  ).slice(0, maxCards);
  if (found.length === 0) return [];

  const { data: sport, error: sportError } = await db
    .from('sports')
    .select('id')
    .eq('name', 'Baseball')
    .single();
  if (sportError) throw sportError;
  const cardIds: string[] = [];
  for (const candidate of found) {
    const id = await cardId(db, sport.id, candidate);
    if (!cardIds.includes(id)) cardIds.push(id);
  }
  return cardIds;
}

export default {
  fetch: withSupabase({ auth: 'user' }, async (request, ctx) => {
    if (request.method !== 'POST') return error(405, 'Use POST.');
    const body = await request.json().catch(() => null);
    const raw = body?.query;
    if (typeof raw !== 'string') return error(400, 'Send a query.');
    const query = normalizeQuery(raw);
    if (query.length < 3 || query.length > 100) {
      return error(400, 'Search with 3 to 100 characters.');
    }

    const db = ctx.supabaseAdmin;
    const { data: cached, error: cacheError } = await db
      .from('catalog_searches')
      .select('card_ids, searched_at')
      .eq('query', query)
      .maybeSingle();
    if (cacheError) return error(500, 'Could not read the catalog.');
    if (
      cached &&
      Date.now() - new Date(cached.searched_at).getTime() < searchFreshMillis
    ) {
      return Response.json({ cards: await entries(db, cached.card_ids) });
    }

    try {
      const cardIds = await searchEbay(db, query);
      const { error: saveError } = await db.from('catalog_searches').upsert({
        query,
        card_ids: cardIds,
        searched_at: new Date().toISOString(),
      });
      if (saveError) throw saveError;
      return Response.json({ cards: await entries(db, cardIds) });
    } catch (e) {
      if (e instanceof EbayNotSetUp) {
        return error(503, 'eBay is not set up yet.');
      }
      if (e instanceof EbayError) {
        console.error(e.message);
        // Fall back to what an older search found, if anything.
        if (cached) {
          return Response.json({ cards: await entries(db, cached.card_ids) });
        }
        return error(502, 'eBay is not responding.');
      }
      console.error(e);
      return error(500, 'Could not search the catalog.');
    }
  }),
};
