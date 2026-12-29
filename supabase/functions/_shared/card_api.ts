// Calls The Card API (thecardapi.com) for sales of cards. Needs the
// CARD_API_KEY secret.

import type { Sale } from '../sold-prices/sales.ts';

const baseUrl = 'https://www.thecardapi.com/api/v1';

export class CardApiError extends Error {}

/** Thrown when the CARD_API_KEY secret isn't set. */
export class CardApiNotSetUp extends Error {}

async function get(
  path: string,
  keyHeader: string,
  params: Record<string, string> = {},
): Promise<Record<string, unknown>> {
  const key = Deno.env.get('CARD_API_KEY');
  if (!key) throw new CardApiNotSetUp('CARD_API_KEY is not set');
  const response = await fetch(`${baseUrl}${path}?${new URLSearchParams(params)}`, {
    headers: { [keyHeader]: key },
    redirect: 'error', // Never pass the key on to another site.
    signal: AbortSignal.timeout(40_000), // Searches can take 20 seconds.
  });
  if (!response.ok) {
    throw new CardApiError(`The Card API ${path} failed: ${response.status}`);
  }
  return await response.json();
}

/**
 * Whether the key's plan allows saving prices. The free plan doesn't, and is
 * the one with no daily catalog allowance: paid plans and trials have at least
 * 200 records a day. Uses up nothing.
 */
export async function maySavePrices(): Promise<boolean> {
  const { limit } = await get('/catalog/usage', 'x-api-key');
  return typeof limit === 'number' && limit >= 200;
}

/** Sales matching [params], newest first. */
export async function searchSales(
  params: Record<string, string>,
): Promise<Sale[]> {
  const body = await get('/market/sales', 'x-market-api-key', params);
  return (body.data as Sale[] | undefined) ?? [];
}
