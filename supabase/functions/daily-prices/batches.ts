// Works through a list a few items at a time. No Deno or network code here,
// so Node can test it (see batches.test.ts).

export type Tally = { done: number; failed: number; skipped: number };

/**
 * Runs [work] on each item, [size] at once. Stops early when a whole batch
 * fails, as when eBay is down or its daily limit is used up, or when
 * [outOfTime] says so; the items left are counted as skipped.
 */
export async function inBatches<T>(
  items: T[],
  size: number,
  work: (item: T) => Promise<void>,
  outOfTime: () => boolean = () => false,
): Promise<Tally> {
  const tally = { done: 0, failed: 0, skipped: 0 };
  for (let i = 0; i < items.length; i += size) {
    if (outOfTime()) {
      tally.skipped = items.length - i;
      break;
    }
    const batch = items.slice(i, i + size);
    const results = await Promise.allSettled(batch.map(work));
    let failed = 0;
    for (const result of results) {
      if (result.status === 'fulfilled') continue;
      failed++;
      console.error(result.reason);
    }
    tally.failed += failed;
    tally.done += batch.length - failed;
    if (failed === batch.length) {
      tally.skipped = items.length - i - batch.length;
      break;
    }
  }
  return tally;
}
