// Calls eBay's Browse API with an application token.

import { tradingCardSinglesCategory, type ItemSummary } from './listings.ts';

const tokenUrl = 'https://api.ebay.com/identity/v1/oauth2/token';
const searchUrl = 'https://api.ebay.com/buy/browse/v1/item_summary/search';
const scope = 'https://api.ebay.com/oauth/api_scope';

export class EbayError extends Error {}

let cachedToken: { value: string; expiresAt: number } | null = null;

/** An application token, reused until a minute before it expires. */
async function token(clientId: string, clientSecret: string): Promise<string> {
  if (cachedToken && cachedToken.expiresAt > Date.now() + 60_000) {
    return cachedToken.value;
  }
  const response = await fetch(tokenUrl, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/x-www-form-urlencoded',
      Authorization: `Basic ${btoa(`${clientId}:${clientSecret}`)}`,
    },
    body: new URLSearchParams({ grant_type: 'client_credentials', scope }),
  });
  if (!response.ok) {
    throw new EbayError(`eBay token request failed: ${response.status}`);
  }
  const body = await response.json();
  cachedToken = {
    value: body.access_token,
    expiresAt: Date.now() + Number(body.expires_in) * 1000,
  };
  return cachedToken.value;
}

/** Buy It Now listings for [query] among US trading card singles. */
export async function searchCards(
  query: string,
  credentials: { clientId: string; clientSecret: string },
): Promise<ItemSummary[]> {
  const url = new URL(searchUrl);
  url.search = new URLSearchParams({
    q: query,
    category_ids: tradingCardSinglesCategory,
    filter: 'buyingOptions:{FIXED_PRICE}',
    limit: '100',
  }).toString();
  const accessToken = await token(
    credentials.clientId,
    credentials.clientSecret,
  );
  const response = await fetch(url, {
    headers: {
      Authorization: `Bearer ${accessToken}`,
      'X-EBAY-C-MARKETPLACE-ID': 'EBAY_US',
    },
  });
  if (response.status === 401) cachedToken = null;
  if (!response.ok) {
    throw new EbayError(`eBay search failed: ${response.status}`);
  }
  const body = await response.json();
  return body.itemSummaries ?? [];
}
