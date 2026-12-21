// Saves the day's asking prices for the cards in people's collections, so
// their history has no gaps. The database calls this once a day; see the
// daily_prices migration.
//
// POST with an x-job-password header -> { done, failed, skipped }
//
// The database makes the password and checks it, so nobody has to copy it
// anywhere. Deploy with --no-verify-jwt, since the caller isn't a user.

import { withSupabase } from 'npm:@supabase/server@1';

import { lookUpCard } from '../_shared/card_prices.ts';
import { inBatches } from './batches.ts';

/** One eBay call each, out of 5,000 a day shared with people's searches. */
const maxCards = 500;

const cardsAtOnce = 5;

/** Supabase stops a function after 150 seconds on its free plan. */
const maxMillis = 110 * 1000;

type CardToPrice = {
  id: string;
  player: string;
  year: number;
  number: string;
  variant: string | null;
  set_name: string;
};

function error(status: number, message: string): Response {
  return Response.json({ error: message }, { status });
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
    const { data, error: dbError } = await db.rpc('cards_to_price', {
      max_cards: maxCards,
    });
    if (dbError) {
      console.error(dbError.message);
      return error(500, 'Could not read the cards.');
    }

    const tally = await inBatches(
      data as CardToPrice[],
      cardsAtOnce,
      async ({ id, set_name, ...card }) => {
        const { saved } = await lookUpCard(db, id, {
          ...card,
          setName: set_name,
        });
        if (!saved) throw new Error(`Prices not saved for card ${id}`);
      },
      () => Date.now() - started > maxMillis,
    );
    console.log('Daily prices:', JSON.stringify(tally));
    return Response.json(tally);
  }),
};
