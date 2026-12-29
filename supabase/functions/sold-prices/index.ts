// Saves what the cards in people's collections typically sold for lately, at
// the grades they own. The database calls this once a day; see the sold_prices
// migration.
//
// POST with an x-job-password header -> { done, failed, skipped }
//
// Only the typical price is saved, never the sales themselves. Saves nothing
// if The Card API's key is on its free plan, which doesn't allow it.
//
// Like daily-prices, it checks the database's password, so deploy it with
// --no-verify-jwt.

import type { SupabaseClient } from 'npm:@supabase/supabase-js@2';
import { withSupabase } from 'npm:@supabase/server@1';

import {
  CardApiNotSetUp,
  maySavePrices,
  searchSales,
} from '../_shared/card_api.ts';
import { inBatches } from '../daily-prices/batches.ts';
import {
  type SoldPrice,
  salesQuery,
  salesRead,
  searchWindows,
  soldPrice,
} from './sales.ts';

/** At up to 200 sales each, under the 10,000 a day of the Plus plan. */
const maxCards = 45;

const cardsAtOnce = 5;

/**
 * Supabase stops a function after 150 seconds on its free plan. A batch
 * started just before this can take 80 more, for two searches.
 */
const maxMillis = 65 * 1000;

type CardToPrice = {
  id: string;
  grade: string;
  player: string;
  year: number;
  number: string;
  variant: string | null;
  set_name: string;
};

function error(status: number, message: string): Response {
  return Response.json({ error: message }, { status });
}

/** Saves one card's price at one grade, if it sold. */
async function priceCard(
  db: SupabaseClient,
  { id, grade, set_name, ...rest }: CardToPrice,
): Promise<void> {
  const card = { ...rest, setName: set_name };
  const [grader, score] = grade.split('-');
  let price: SoldPrice | null = null;
  for (const window of searchWindows(new Date())) {
    const sales = await searchSales({
      q: salesQuery(card),
      ...window,
      limit: String(salesRead),
      ...(score
        ? { grader: grader.toUpperCase(), grade: score }
        : { graded: 'false' }),
    });
    price = soldPrice(sales, card, grade);
    // To tune the matching.
    console.log(
      `${id} ${grade} from ${window.date_from}: ` +
        `read ${sales.length}, used ${price?.sales ?? 0}`,
    );
    if (price) break;
  }
  if (!price) return;
  const { error: saveError } = await db.from('sold_prices').upsert({
    card_id: id,
    grade,
    date: new Date().toISOString().slice(0, 10),
    ...price,
  });
  if (saveError) throw new Error(`Not saved for ${id}: ${saveError.message}`);
}

export default {
  fetch: withSupabase({ auth: 'none' }, async (request, ctx) => {
    if (request.method !== 'POST') return error(405, 'Use POST.');
    const password = request.headers.get('x-job-password');
    if (!password) return error(401, 'Not allowed.');

    const db = ctx.supabaseAdmin;
    const { data: allowed, error: checkError } = await db.rpc(
      'is_job_password',
      { attempt: password },
    );
    if (checkError) return error(500, 'Could not check the password.');
    if (allowed !== true) return error(401, 'Not allowed.');

    const started = Date.now();
    try {
      if (!(await maySavePrices())) {
        console.error('Nothing saved: the Card API key is on the free plan.');
        return error(403, 'The Card API plan does not allow saving prices.');
      }
    } catch (e) {
      console.error(String(e));
      return e instanceof CardApiNotSetUp
        ? error(503, 'The Card API is not set up yet.')
        : error(502, 'The Card API is not responding.');
    }

    const { data, error: dbError } = await db.rpc('cards_to_price_sold', {
      max_cards: maxCards,
    });
    if (dbError) {
      console.error(dbError.message);
      return error(500, 'Could not read the cards.');
    }
    const tally = await inBatches(
      data as CardToPrice[],
      cardsAtOnce,
      (card) => priceCard(db, card),
      () => Date.now() - started > maxMillis,
    );
    console.log('Sold prices:', JSON.stringify(tally));
    return Response.json(tally);
  }),
};
