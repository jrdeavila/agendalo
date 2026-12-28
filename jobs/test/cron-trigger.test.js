import { test } from 'node:test';
import assert from 'node:assert/strict';
import worker from '../../deploy/cron-trigger/worker.mjs';

const env = { GITHUB_TOKEN: 'x', GITHUB_REPO: 'due/repo' };

test('disparador: lanza cron.yml en main y falla si GitHub lo rechaza', async (t) => {
  const calls = [];
  let status = 204;
  t.mock.method(globalThis, 'fetch', async (url, init) => {
    calls.push({ url, init });
    return new Response(status === 204 ? null : 'Bad credentials', { status });
  });
  await worker.scheduled({}, env);
  assert.equal(calls[0].url, 'https://api.github.com/repos/due/repo/actions/workflows/cron.yml/dispatches');
  assert.equal(calls[0].init.body, '{"ref":"main"}');
  status = 401;
  await assert.rejects(worker.scheduled({}, env), /401/);
  await assert.rejects(worker.scheduled({}, {}), /GITHUB_TOKEN/);
});
