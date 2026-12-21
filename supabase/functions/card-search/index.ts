// Searches the card catalog, growing it from eBay listings, for signed-in
// users.
//
// POST { "query": "trout 2011 topps update" }
//   -> { "cards": [{ "card": Card, "set": CardSet }] }
//
// A query not searched in the last week is looked up on eBay: one search for
// listings and a summary of their item specifics, then each listing's full
// details, one call apiece. Listings that agree on a card's player, year,
// set, number and parallel become catalog cards. A broad query that finds few
// cards is searched again within the sets listed most. The cards found are
// kept with the query, so searching it again costs eBay nothing.
//
// Cards already in the catalog that fit the query are added to the results.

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
  matchesQuery,
  narrowerQueries,
  normalizeQuery,
  sameCard,
} from './catalog.ts';

/**
 * Listings read per new query, each one eBay call. eBay allows 5,000 calls a
 * day: about 230 new queries, or 90 broad ones.
 */
const listingsRead = 20;

/** Listings read in each set tried for a broad query. */
const listingsReadPerSet = 10;

/** Cards added from eBay per query at most. */
const maxCards = 20;

/** Cards returned at most, with those already in the catalog. */
const maxResults = 50;

/** Rows the database returns at once. */
const pageSize = 1000;

/** How long a query's results stand before eBay is asked again. */
const searchFreshMillis = 7 * 24 * 60 * 60 * 1000;

const cardColumns = 'id, set_id, player, year, number, variant, image_url';
const setColumns = 'id, sport_id, name';

type CardRow = {
  id: string;
  set_id: string;
  player: string;
  year: number;
  number: string;
  variant: string | null;
  image_url: string | null;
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

/** Cards already in the catalog that fit [query], newest first. */
async function savedMatches(
  db: SupabaseClient,
  query: string,
): Promise<string[]> {
  const matches: { id: string; year: number }[] = [];
  for (let from = 0; ; from += pageSize) {
    const { data, error: dbError } = await db
      .from('cards')
      .select(`${cardColumns}, card_sets(name)`)
      .order('id')
      .range(from, from + pageSize - 1);
    if (dbError) throw dbError;
    const rows = data as unknown as (CardRow & {
      card_sets: { name: string };
    })[];
    for (const row of rows) {
      if (matchesQuery({ ...row, setName: row.card_sets.name }, query)) {
        matches.push(row);
      }
    }
    if (rows.length < pageSize) break;
  }
  return matches.sort((a, b) => b.year - a.year).map((card) => card.id);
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
  if (existing) {
    if (!existing.image_url && candidate.imageUrl) {
      const { error: photoError } = await db
        .from('cards')
        .update({ image_url: candidate.imageUrl })
        .eq('id', existing.id);
      if (photoError) throw photoError;
    }
    return existing.id;
  }
  const { data, error: insertError } = await db
    .from('cards')
    .insert({
      set_id: set,
      player: candidate.player,
      year: candidate.year,
      number: candidate.number,
      variant: candidate.variant,
      image_url: candidate.imageUrl,
    })
    .select('id')
    .single();
  if (insertError) throw insertError;
  return data.id;
}

/** The top listings for [query], in full, and a summary of all of them. */
async function readListings(query: string, count: number) {
  const body = await searchItems(query, {
    fieldgroups: 'ASPECT_REFINEMENTS,MATCHING_ITEMS',
    limit: String(count),
  });
  const ids = ((body.itemSummaries as { itemId?: string }[] | undefined) ?? [])
    .flatMap((summary) => (summary.itemId ? [summary.itemId] : []))
    .slice(0, count);
  const refinement = body.refinement as
    | { aspectDistributions?: AspectDistribution[] }
    | undefined;
  return {
    items: (await getItems(ids)) as (Item & { itemId?: string })[],
    distributions: refinement?.aspectDistributions ?? [],
  };
}

/** Cards for [query] from eBay, saved to the catalog, best first. */
async function searchEbay(
  db: SupabaseClient,
  query: string,
): Promise<string[]> {
  const { items, distributions } = await readListings(query, listingsRead);
  let found = candidates(items, distributions, query);

  const narrower = narrowerQueries(query, found.length, distributions);
  if (narrower.length > 0) {
    const results = await Promise.allSettled(
      narrower.map((q) => readListings(q, listingsReadPerSet)),
    );
    // The same listing can turn up twice, but should count once.
    const seen = new Set(items.map((item) => item.itemId));
    for (const result of results) {
      if (result.status === 'rejected') {
        console.error('Narrower search failed:', result.reason);
        continue;
      }
      for (const item of result.value.items) {
        if (item.itemId && seen.has(item.itemId)) continue;
        seen.add(item.itemId);
        items.push(item);
      }
    }
    found = candidates(items, distributions, query);
  }
  found = found.slice(0, maxCards);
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
    const earlier: string[] = cached?.card_ids ?? [];

    /** The cards given, then others in the catalog that fit the query. */
    const respond = async (cardIds: string[]) => {
      const all = new Set([...cardIds, ...(await savedMatches(db, query))]);
      return Response.json({
        cards: await entries(db, [...all].slice(0, maxResults)),
      });
    };

    try {
      if (
        earlier.length > 0 &&
        Date.now() - new Date(cached!.searched_at).getTime() < searchFreshMillis
      ) {
        return await respond(earlier);
      }
      const cardIds = await searchEbay(db, query);
      // Finding nothing isn't kept, so the next search tries again.
      if (cardIds.length > 0) {
        const { error: saveError } = await db.from('catalog_searches').upsert({
          query,
          card_ids: cardIds,
          searched_at: new Date().toISOString(),
        });
        if (saveError) throw saveError;
      }
      return await respond(cardIds);
    } catch (e) {
      if (e instanceof EbayNotSetUp) {
        return error(503, 'eBay is not set up yet.');
      }
      if (e instanceof EbayError) {
        console.error(e.message);
        // Fall back to the catalog, if it has anything that fits.
        const saved = new Set([...earlier, ...(await savedMatches(db, query))]);
        if (saved.size > 0) {
          return Response.json({
            cards: await entries(db, [...saved].slice(0, maxResults)),
          });
        }
        return error(502, 'eBay is not responding.');
      }
      console.error(e);
      return error(500, 'Could not search the catalog.');
    }
  }),
};
