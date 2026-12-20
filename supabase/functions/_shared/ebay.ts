// Calls eBay's Browse API with an application token. Needs the
// EBAY_CLIENT_ID and EBAY_CLIENT_SECRET secrets.

const tokenUrl = 'https://api.ebay.com/identity/v1/oauth2/token';
const browseUrl = 'https://api.ebay.com/buy/browse/v1';
const scope = 'https://api.ebay.com/oauth/api_scope';

/** eBay's "Trading Card Singles" category, under Sports Trading Cards. */
export const tradingCardSinglesCategory = '261328';

export class EbayError extends Error {}

/** Thrown when the eBay secrets aren't set. */
export class EbayNotSetUp extends Error {}

let cachedToken: { value: string; expiresAt: number } | null = null;

/** An application token, reused until a minute before it expires. */
async function token(): Promise<string> {
  if (cachedToken && cachedToken.expiresAt > Date.now() + 60_000) {
    return cachedToken.value;
  }
  const clientId = Deno.env.get('EBAY_CLIENT_ID');
  const clientSecret = Deno.env.get('EBAY_CLIENT_SECRET');
  if (!clientId || !clientSecret) throw new EbayNotSetUp();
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

/** A GET to the Browse API, on the US marketplace. */
async function browse(
  path: string,
  params: Record<string, string>,
): Promise<Record<string, unknown>> {
  const url = new URL(`${browseUrl}${path}`);
  url.search = new URLSearchParams(params).toString();
  const response = await fetch(url, {
    headers: {
      Authorization: `Bearer ${await token()}`,
      'X-EBAY-C-MARKETPLACE-ID': 'EBAY_US',
    },
  });
  if (response.status === 401) cachedToken = null;
  if (!response.ok) {
    throw new EbayError(`eBay ${path} failed: ${response.status}`);
  }
  return await response.json();
}

/** Searches trading card singles. [params] adds to or overrides the query. */
export function searchItems(
  query: string,
  params: Record<string, string> = {},
): Promise<Record<string, unknown>> {
  return browse('/item_summary/search', {
    q: query,
    category_ids: tradingCardSinglesCategory,
    ...params,
  });
}

/**
 * Full details, including item specifics, for each item, a few calls at a
 * time. eBay's call for several items at once needs its approval, so each
 * item is one call. Items that fail are left out; if all fail, so does this.
 */
export async function getItems(
  itemIds: string[],
  concurrency = 5,
): Promise<unknown[]> {
  const items: unknown[] = [];
  let failure: unknown = null;
  for (let i = 0; i < itemIds.length; i += concurrency) {
    const results = await Promise.allSettled(
      itemIds
        .slice(i, i + concurrency)
        .map((id) => browse(`/item/${encodeURIComponent(id)}`, {})),
    );
    for (const result of results) {
      if (result.status === 'fulfilled') items.push(result.value);
      else failure = result.reason;
    }
  }
  if (items.length === 0 && failure) throw failure;
  return items;
}
