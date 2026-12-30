// Searches the card catalog, growing it from eBay listings, for signed-in
// users.
//
// POST { "query": "trout 2011 topps update" }
//   -> { "cards": [{ "card": Card, "set": CardSet }], "close": boolean }
//
// A query not searched in the last week is looked up on eBay: one call for up
// to 200 listings and a summary of their item specifics, then the full details
// of the top ones, one call apiece. Those that clearly name one card, in their
// details or their title, become catalog cards. A broad query is searched
// again within the sets listed most, by title alone. The cards found are kept
// with the query, so searching it again costs eBay nothing.
//
// Cards already in the catalog that fit the query are added to the results. If
// nothing fits every word, "close" is true and the cards are near misses.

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
  type Listed,
  bestMatches,
  candidates,
  cardKey,
  detailedCards,
  narrowerQueries,
  normalizeQuery,
  sameCard,
} from './catalog.ts';
import { knownNames, titleCard } from './titles.ts';

/**
 * Listings read in full per new query, each one eBay call. With the searches
 * themselves, a query costs up to 27 of the 5,000 calls eBay allows a day:
 * at least 185 new queries.
 */
const listingsRead = 20;

/** Listings per search, all in one call. The most eBay gives. */
const titlesRead = 200;

/** Cards added from eBay per query at most. */
const maxCards = 50;

/** Near misses shown, and added, at most. */
const maxCloseCards = 12;

/** Cards returned at most, with those already in the catalog. */
const maxResults = 100;

/** Rows the database returns at once. */
const pageSize = 1000;

/** How long a query's results stand before eBay is asked again. */
const searchFreshMillis = 7 * 24 * 60 * 60 * 1000;

/** Fewer cards than this are looked for again after a day instead. */
const fewResults = 10;
const fewFreshMillis = 24 * 60 * 60 * 1000;

/** Searches kept from before this called every card baseball. */
const readMoreSince = Date.parse('2026-12-30T15:00:00Z');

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
    // A card has one set, though the client's types say a list.
    (data as unknown as (CardRow & { card_sets: SetRow })[]).map((row) => [
      row.id,
      row,
    ]),
  );
  return cardIds.flatMap((id) => {
    const row = byId.get(id);
    if (!row) return [];
    const { card_sets: set, ...card } = row;
    return [{ card, set }];
  });
}

type SavedCard = CardRow & { card_sets: { name: string } };

/** Every card in the catalog, or only those from [years]. */
async function savedCards(
  db: SupabaseClient,
  years?: number[],
): Promise<SavedCard[]> {
  const cards: SavedCard[] = [];
  for (let from = 0; ; from += pageSize) {
    let request = db.from('cards').select(`${cardColumns}, card_sets(name)`);
    if (years) request = request.in('year', years);
    const { data, error: dbError } = await request
      .order('id')
      .range(from, from + pageSize - 1);
    if (dbError) throw dbError;
    const rows = data as unknown as SavedCard[];
    cards.push(...rows);
    if (rows.length < pageSize) return cards;
  }
}

/** Cards already in the catalog that fit [query], newest first. */
async function savedMatches(db: SupabaseClient, query: string) {
  const { matches, close } = bestMatches(
    await savedCards(db),
    query,
    (row) => ({ ...row, setName: row.card_sets.name }),
  );
  if (!close) matches.sort((a, b) => b.year - a.year);
  return { ids: matches.map((card) => card.id), close };
}

/** Ids of the sets named, by lowercase name, adding those that are new. */
async function setIds(
  db: SupabaseClient,
  sportId: string,
  names: string[],
): Promise<Map<string, string>> {
  const ids = new Map<string, string>();
  for (let from = 0; ; from += pageSize) {
    const { data, error: findError } = await db
      .from('card_sets')
      .select('id, name')
      .eq('sport_id', sportId)
      .order('id')
      .range(from, from + pageSize - 1);
    if (findError) throw findError;
    for (const set of data) ids.set(set.name.toLowerCase(), set.id);
    if (data.length < pageSize) break;
  }
  const missing = new Map(
    names
      .filter((name) => !ids.has(name.toLowerCase()))
      .map((name) => [name.toLowerCase(), name]),
  );
  if (missing.size > 0) {
    const { data, error: insertError } = await db
      .from('card_sets')
      .upsert(
        [...missing.values()].map((name) => ({ sport_id: sportId, name })),
        { onConflict: 'sport_id,name' },
      )
      .select('id, name');
    if (insertError) throw insertError;
    for (const set of data) ids.set(set.name.toLowerCase(), set.id);
  }
  return ids;
}

/**
 * The cards' ids, in order. Reuses a row that is the same card spelled
 * differently, giving it a photo if it had none.
 */
async function saveCards(
  db: SupabaseClient,
  found: CardCandidate[],
  retry = true,
): Promise<string[]> {
  if (found.length === 0) return [];
  const { data: sports, error: sportError } = await db
    .from('sports')
    .select('id, name');
  if (sportError) throw sportError;
  // From any set, since the same card may be saved under another name for it.
  const saved = await savedCards(db, [
    ...new Set(found.map((card) => card.year)),
  ]);
  const rows = found.map(
    (card) =>
      saved.find((row) =>
        sameCard({ ...row, setName: row.card_sets.name }, card),
      ) ?? null,
  );

  await Promise.all(
    rows.map(async (row, i) => {
      if (!row || row.image_url || !found[i].imageUrl) return;
      const { error: photoError } = await db
        .from('cards')
        .update({ image_url: found[i].imageUrl })
        .eq('id', row.id);
      if (photoError) throw photoError;
    }),
  );

  const setsBySport = new Map<string, Map<string, string>>();
  for (const name of new Set(
    found.flatMap((card, i) => (rows[i] ? [] : [card.sport])),
  )) {
    const sport = sports.find((s) => s.name === name);
    if (!sport) throw new Error(`The database has no ${name}.`);
    const names = found.flatMap((card, i) =>
      !rows[i] && card.sport === name ? [card.setName] : [],
    );
    setsBySport.set(name, await setIds(db, sport.id, names));
  }
  const setOf = (card: CardCandidate) =>
    setsBySport.get(card.sport)!.get(card.setName.toLowerCase())!;

  const added = found.flatMap((card, i) =>
    rows[i]
      ? []
      : [
          {
            id: crypto.randomUUID(),
            set_id: setOf(card),
            player: card.player,
            year: card.year,
            number: card.number,
            variant: card.variant,
            image_url: card.imageUrl,
          },
        ],
  );
  if (added.length > 0) {
    const { error: insertError } = await db.from('cards').insert(added);
    // Someone else's search just added one of them, so look again.
    if (insertError?.code === '23505' && retry) {
      return await saveCards(db, found, false);
    }
    if (insertError) throw insertError;
  }
  let next = 0;
  return [...new Set(rows.map((row) => row?.id ?? added[next++].id))];
}

type Summary = {
  itemId?: string;
  title?: string;
  image?: { imageUrl?: string };
};

/** Up to [titlesRead] listings for [query], and a summary of all of them. */
async function readTitles(query: string, correct = false) {
  const body = await searchItems(query, {
    fieldgroups: 'ASPECT_REFINEMENTS,MATCHING_ITEMS',
    limit: String(titlesRead),
    ...(correct ? { auto_correct: 'KEYWORD' } : {}),
  });
  const refinement = body.refinement as
    | { aspectDistributions?: AspectDistribution[] }
    | undefined;
  return {
    summaries: (body.itemSummaries as Summary[] | undefined) ?? [],
    distributions: refinement?.aspectDistributions ?? [],
  };
}

/** Cards for [query] from eBay, saved to the catalog, best first. */
async function searchEbay(db: SupabaseClient, query: string) {
  let { summaries, distributions } = await readTitles(query);
  if (summaries.length === 0) {
    ({ summaries, distributions } = await readTitles(query, true));
  }
  const topIds = summaries
    .flatMap((summary) => (summary.itemId ? [summary.itemId] : []))
    .slice(0, listingsRead);
  const details = (await getItems(topIds)) as (Item & { itemId?: string })[];
  // A listing counts once, by its details if they say enough.
  const seen = new Set<string>();
  const listed: Listed[] = [];
  for (const item of details) {
    const cards = detailedCards([item], distributions);
    if (cards.length > 0 && item.itemId) seen.add(item.itemId);
    listed.push(...cards);
  }
  const read = listed.map(({ card }) => card);
  const addTitles = (from: Summary[], summary: AspectDistribution[]) => {
    const known = knownNames([...distributions, ...summary], read);
    for (const { itemId, title, image } of from) {
      if (!itemId || !title || seen.has(itemId)) continue;
      seen.add(itemId);
      const card = titleCard(title, known);
      if (card) listed.push({ card, imageUrl: image?.imageUrl ?? null });
    }
  };
  addTitles(summaries, []);

  const best = () => bestMatches(candidates(listed), query, (card) => card);
  let { matches, close } = best();
  const narrower = narrowerQueries(
    query,
    close ? 0 : matches.length,
    distributions,
  );
  if (narrower.length > 0) {
    const results = await Promise.allSettled(
      narrower.map((q) => readTitles(q)),
    );
    for (const result of results) {
      if (result.status === 'fulfilled') {
        addTitles(result.value.summaries, result.value.distributions);
      } else {
        console.error('Narrower search failed:', result.reason);
      }
    }
    ({ matches, close } = best());
  }
  // To tune the reading of titles, without who searched.
  console.log(
    `Listings: ${seen.size}, read: ${listed.length}, cards: ${matches.length}` +
      (close ? ' (close)' : ''),
  );
  return { found: matches.slice(0, close ? maxCloseCards : maxCards), close };
}

export default {
  fetch: withSupabase({ auth: 'user' }, async (request, ctx) => {
    if (request.method !== 'POST') return error(405, 'Use POST.');
    const body = await request.json().catch(() => null);
    const raw = body?.query;
    if (typeof raw !== 'string') return error(400, 'Send a query.');
    const query = normalizeQuery(raw);
    // Only a grade, which doesn't name a card.
    if (query === '' && raw.trim().length >= 3) {
      return Response.json({ cards: [], close: false });
    }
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

    /**
     * The cards given, then others in the catalog that fit the query. Exact
     * matches from either leave out the other's near misses.
     */
    const respond = async (cardIds: string[], close = false) => {
      const saved = await savedMatches(db, query);
      const exact = [
        ...(close ? [] : cardIds),
        ...(saved.close ? [] : saved.ids),
      ];
      const ids =
        exact.length > 0
          ? [...new Set(exact)].slice(0, maxResults)
          : [...new Set([...cardIds, ...saved.ids])].slice(0, maxCloseCards);
      // The same card can be saved twice, spelled differently.
      const seen = new Set<string>();
      const cards = (await entries(db, ids)).filter(({ card, set }) => {
        const key = cardKey({ ...card, setName: set.name });
        if (seen.has(key)) return false;
        seen.add(key);
        return true;
      });
      return Response.json({
        cards,
        close: exact.length === 0 && ids.length > 0,
      });
    };

    const searchedAt = cached ? Date.parse(cached.searched_at) : 0;
    const freshFor =
      earlier.length < fewResults ? fewFreshMillis : searchFreshMillis;
    try {
      if (
        earlier.length > 0 &&
        searchedAt >= readMoreSince &&
        Date.now() - searchedAt < freshFor
      ) {
        return await respond(earlier);
      }
      const { found, close } = await searchEbay(db, query);
      const cardIds = await saveCards(db, found);
      // Finding nothing, or only near misses, isn't kept, so the next search
      // tries again.
      if (cardIds.length > 0 && !close) {
        const { error: saveError } = await db.from('catalog_searches').upsert({
          query,
          card_ids: cardIds,
          searched_at: new Date().toISOString(),
        });
        if (saveError) throw saveError;
      }
      return await respond(cardIds, close);
    } catch (e) {
      if (e instanceof EbayNotSetUp) {
        return error(503, 'eBay is not set up yet.');
      }
      if (e instanceof EbayError) {
        console.error(e.message);
        // Fall back to the catalog, if it has anything that fits.
        const response = await respond(earlier);
        const { cards } = await response.clone().json();
        if (cards.length > 0) return response;
        return error(502, 'eBay is not responding.');
      }
      console.error(e);
      return error(500, 'Could not search the catalog.');
    }
  }),
};
