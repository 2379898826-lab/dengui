// Exercise the same compiled MoonBit index as the DOM host. Run in a fresh
// Node process with --expose-gc so previous samples cannot retain an index.
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
const source = await readFile(process.argv[2]);
const index = await import('data:text/javascript;base64,'+source.toString('base64'));
const n = 1_000_000, viewport = 640, limit = 8_000_000;
function memory() {
  global.gc();
  global.gc();
  const {heapUsed, arrayBuffers} = process.memoryUsage();
  return heapUsed + arrayBuffers;
}
function fill(rows, count, stride) {
  let changed = 0;
  for (let i = 0; i < count; i += stride) {
    if (index.measure(rows, i, 60.25 + i % 57)) changed++;
  }
  return changed;
}
function seek(rows, count) {
  let misaligned = 0;
  for (let i = 0; i < count; i++) {
    const target = (i * 7919) % (n - 20);
    const y = index.restore(rows, index.anchorAt(target), viewport, limit);
    const range = JSON.parse(index.windowFor(rows, y, viewport, 4, limit));
    const top = range.offset - y;
    if (range.first !== target) misaligned++;
    assert.ok(top <= 0 && range.end > target);
  }
  return misaligned;
}
function sample(stride) {
  const base = memory();
  const rows = index.newIndex(n, 80);
  const start = performance.now();
  const changed = fill(rows, n, stride);
  const fillMs = performance.now()-start;
  assert.equal(changed, Math.ceil(n/stride));
  const retainedBytes = memory()-base;
  const before = performance.now();
  const misaligned = seek(rows, 10_000);
  const seekMs = performance.now()-before;
  const bottom = JSON.parse(index.windowFor(rows, Infinity, viewport, 0, limit));
  assert.equal(bottom.end,n);
  assert.equal(bottom.extent,limit);
  return {stride, changed, retainedBytes, fillMs, seekMs, misaligned};
}
function warm() {
  const rows = index.newIndex(n,80);
  fill(rows, 50_000, 1);
  seek(rows, 10_000);
}
warm();
console.log(JSON.stringify({engine:process.version, n, samples:[sample(67),sample(1)]}));
