import assert from 'node:assert/strict';
import { test } from 'node:test';

import { inBatches } from './batches.ts';

test('works through every item, a few at once', async () => {
  const seen: number[] = [];
  let running = 0;
  let most = 0;
  const tally = await inBatches([1, 2, 3, 4, 5], 2, async (n) => {
    most = Math.max(most, ++running);
    await Promise.resolve();
    running--;
    seen.push(n);
  });
  assert.deepEqual(seen, [1, 2, 3, 4, 5]);
  assert.equal(most, 2);
  assert.deepEqual(tally, { done: 5, failed: 0, skipped: 0 });
});

test('carries on past one failure', async (t) => {
  t.mock.method(console, 'error', () => {});
  const tally = await inBatches([1, 2, 3, 4], 2, async (n) => {
    if (n === 1) throw new Error('failed');
  });
  assert.deepEqual(tally, { done: 3, failed: 1, skipped: 0 });
});

test('stops when a whole batch fails', async (t) => {
  t.mock.method(console, 'error', () => {});
  const tally = await inBatches([1, 2, 3, 4, 5], 2, async () => {
    throw new Error('eBay is down');
  });
  assert.deepEqual(tally, { done: 0, failed: 2, skipped: 3 });
});

test('stops when out of time', async () => {
  let batches = 0;
  const tally = await inBatches(
    [1, 2, 3],
    1,
    async () => {
      batches++;
    },
    () => batches === 2,
  );
  assert.deepEqual(tally, { done: 2, failed: 0, skipped: 1 });
});
