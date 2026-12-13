// Cross-host Web conformance suite for Dengui (Node.js ESM).
// Usage: node hosts/web/conformance.test.mjs [path/to/bundle.js]
import assert from 'node:assert/strict';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { createDengCore } from './deng-core.js';

const bundleArg = process.argv[2] ?? './dist/web/todo/bundle.js';
const bundleUrl = pathToFileURL(path.resolve(bundleArg)).href;
const bundle = await import(bundleUrl);

// 1 & 2: Synchronous throw and rejected Promise both resolve structured error and settle cleanly
{
  const core = createDengCore(bundle, {
    effects: {
      'storage.get': async () => {
        throw new Error('sync boom');
      },
      'storage.set': () => Promise.reject(new Error('async reject')),
      'timer.after': async () => ({ ok: true }),
    },
  });
  core.start();
  core.dispatch({ type: 'edit_draft', text: 'conformance' });
  core.dispatch({ type: 'add' });
  await new Promise((r) => setTimeout(r, 60));
  const settled = core.debug({ cmd: 'wait_settle' });
  assert.equal(settled.settled, true, `expected settled after throw/reject: ${JSON.stringify(settled)}`);
  assert.equal(settled.pending_effects, 0);
}

// 3: Cancelled effects abort in-flight AbortSignal and do not resolve late
{
  let firstSignal = null;
  let callCount = 0;
  const core = createDengCore(bundle, {
    effects: {
      'storage.get': async () => ({ ok: true, found: false, value: null }),
      'storage.set': async () => ({ ok: true }),
      'timer.after': (_payload, signal) =>
        new Promise((resolve) => {
          callCount += 1;
          if (callCount === 1) {
            firstSignal = signal;
          }
          const t = setTimeout(() => resolve({ ok: true }), 40);
          signal.addEventListener('abort', () => {
            clearTimeout(t);
            resolve({ ok: false, error: 'aborted' });
          });
        }),
    },
  });
  core.start();
  core.dispatch({ type: 'edit_draft', text: 'first' });
  core.dispatch({ type: 'add' });
  await Promise.resolve();
  core.dispatch({ type: 'edit_draft', text: 'second' });
  core.dispatch({ type: 'add' });
  await Promise.resolve();
  assert.ok(firstSignal && firstSignal.aborted, 'expected first toast timer AbortSignal to be aborted on replacement');
  await new Promise((r) => setTimeout(r, 80));
  const settled = core.debug({ cmd: 'wait_settle' });
  assert.equal(settled.settled, true, `expected settled after cancellation: ${JSON.stringify(settled)}`);
}

// 4: Deterministic trace_start -> dispatch -> trace_stop -> trace_replay verification
{
  const core = createDengCore(bundle, {
    effects: {
      'storage.get': async () => ({ ok: true, found: false, value: null }),
      'storage.set': async () => ({ ok: true }),
      'timer.after': async () => ({ ok: true }),
    },
  });
  core.start();
  await new Promise((r) => setTimeout(r, 40));
  const started = core.debug({ cmd: 'trace_start' });
  assert.equal(started.ok, true);
  core.dispatch({ type: 'edit_draft', text: 'trace item' });
  core.dispatch({ type: 'add' });
  await new Promise((r) => setTimeout(r, 40));
  const stopped = core.debug({ cmd: 'trace_stop' });
  assert.equal(stopped.ok, true);
  assert.ok(stopped.count >= 2);
  const replay = core.debug({ cmd: 'trace_replay' });
  assert.equal(replay.verified, true, `trace_replay not verified: ${JSON.stringify(replay)}`);
  assert.deepEqual(replay.errors, []);
}

// A real sliced chat bundle exercises the foreign exports and the host queue.
if (process.argv[3]) {
  const chat = await import(pathToFileURL(path.resolve(process.argv[3])).href);
  const core = createDengCore(chat, {
    effects: { 'storage.get': async () => ({ ok: true, found: false, value: null }) },
  });
  const drafts = [];
  let messageRenders = 0;
  core.subscribeSlice('messages', () => { messageRenders += 1; });
  core.subscribe((vm) => {
    if (vm.composer.draft === '') {
      core.debug({ cmd: 'dispatch', event: { type: 'edit_draft', text: '你好🌙' } });
    }
  });
  core.subscribeSlice('composer', ({ draft }, { rev }) => {
    const result = core.debug({ cmd: 'slice', key: 'composer', path: 'draft' });
    assert.equal(result.rev, rev);
    assert.equal(result.value, draft);
    drafts.push(draft);
  });
  core.start();
  assert.deepEqual(drafts, ['', '你好🌙']);
  await new Promise((resolve) => setImmediate(resolve));
  assert.equal(core.debug({ cmd: 'settle' }).settled, true);
  core.debug({ cmd: 'trace_start' });
  const step = core.dispatchBatch([
    { type: 'edit_draft', text: 'a' }, { type: 'edit_draft', text: 'ab' },
  ]);
  assert.deepEqual(step.changed_slices, ['composer']);
  assert.equal(messageRenders, 1);
  assert.deepEqual(core.getViewModel(), core.getSlices());
  assert.equal(core.debug({ cmd: 'stats' }).slice_misses, 1);
  const before = core.getRev();
  core.debug({ cmd: 'trace_stop' });
  const replay = core.debug({ cmd: 'trace_replay' });
  assert.equal(replay.verified, true);
  assert.deepEqual(replay.view_model, core.getViewModel());
  assert.equal(core.getRev(), before);
  console.log(`chat slice conformance ok: ${process.argv[3]}`);
}

console.log(`web conformance ok: ${bundleArg}`);
