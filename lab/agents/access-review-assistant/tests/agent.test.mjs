// Offline tests for agent.mjs: a fake GitHub OIDC endpoint, a fake Entra
// token endpoint and a fake Graph. No network, no tenant, no secret.
//   node --test lab/agents/access-review-assistant/tests/agent.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import { run, readSettings, checkToken, decodeClaims } from '../agent.mjs';

const TENANT = '22222222-2222-2222-2222-222222222222';
const AGENT = '44444444-4444-4444-4444-444444444444';
const BLUEPRINT = '55555555-5555-5555-5555-555555555555';

const env = {
  AGENT_TENANT_ID: TENANT,
  AGENT_BLUEPRINT_APP_ID: BLUEPRINT,
  AGENT_APP_ID: AGENT,
  ACTIONS_ID_TOKEN_REQUEST_URL: 'https://gh.example.test/oidc?x=1',
  ACTIONS_ID_TOKEN_REQUEST_TOKEN: 'gh-request-bearer',
};

const b64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
const jwt = (claims) => `${b64({ alg: 'RS256', typ: 'JWT' })}.${b64(claims)}.c2ln`;
const now = 1800000000;

function fakeWorld({ roles = ['AccessReview.Read.All'], usersStatus = 403, azp = AGENT, lifetime = 3599 } = {}) {
  const seen = [];
  const GH = 'GITHUB-OIDC-TOKEN-VALUE';
  const T1 = jwt({ aud: 'fb60f99c-7a34-4190-8149-302f77469936', sub: AGENT, marker: 'T1' });
  const TR = jwt({ aud: 'https://graph.microsoft.com', azp, roles, idtyp: 'app', iat: now, exp: now + lifetime });
  const json = (status, body) => ({ status, json: async () => body });
  const fetchImpl = async (url, init = {}) => {
    seen.push({ url: String(url), init });
    if (String(url).startsWith('https://gh.example.test/')) {
      assert.match(String(url), /audience=api%3A%2F%2FAzureADTokenExchange/);
      assert.equal(init.headers.Authorization, 'Bearer gh-request-bearer');
      return json(200, { value: GH });
    }
    if (String(url) === `https://login.microsoftonline.com/${TENANT}/oauth2/v2.0/token`) {
      const f = new URLSearchParams(init.body);
      if (f.get('client_id') === BLUEPRINT) {
        assert.equal(f.get('client_assertion'), GH, 'step 1 presents the GitHub token');
        assert.equal(f.get('fmi_path'), AGENT, 'step 1 names the agent in fmi_path');
        assert.equal(f.get('scope'), 'api://AzureADTokenExchange/.default');
        return json(200, { access_token: T1 });
      }
      if (f.get('client_id') === AGENT) {
        assert.equal(f.get('client_assertion'), T1, 'step 2 presents T1, never the GitHub token');
        assert.equal(f.get('scope'), 'https://graph.microsoft.com/.default');
        assert.equal(f.get('fmi_path'), null);
        return json(200, { access_token: TR, expires_in: lifetime });
      }
      return json(400, { error: 'invalid_client', error_codes: [700016] });
    }
    if (String(url).startsWith('https://graph.microsoft.com/v1.0/identityGovernance/accessReviews/definitions')) {
      assert.equal(init.headers.Authorization, `Bearer ${TR}`);
      return json(200, { value: [{ id: '1', displayName: 'Nursing quarterly' }, { id: '2', displayName: 'ICU' }] });
    }
    if (String(url).startsWith('https://graph.microsoft.com/v1.0/users')) {
      return usersStatus === 403
        ? json(403, { error: { code: 'Authorization_RequestDenied', message: 'Insufficient privileges to complete the operation.' } })
        : json(200, { value: [{ id: 'x' }] });
    }
    throw new Error(`unexpected call ${url}`);
  };
  return { fetchImpl, seen, secrets: [GH, T1, TR, 'gh-request-bearer'] };
}

function capture() {
  const lines = [];
  return { log: (l) => lines.push(String(l)), lines };
}

test('as designed: own token, 200 in scope, 403 one step outside', async () => {
  const w = fakeWorld();
  const c = capture();
  const { exitCode, summary } = await run({ env, fetchImpl: w.fetchImpl, log: c.log });
  assert.equal(exitCode, 0);
  assert.equal(summary.calls[0].status, 200);
  assert.equal(summary.calls[0].count, 2);
  assert.equal(summary.calls[1].status, 403);
  assert.equal(summary.calls[1].errorCode, 'Authorization_RequestDenied');
  assert.equal(summary.token.subjectIsAgent, true);
  assert.deepEqual(summary.token.roles, ['AccessReview.Read.All']);
});

test('never prints or returns a token or the GitHub request bearer', async () => {
  const w = fakeWorld();
  const c = capture();
  const { summary } = await run({ env, fetchImpl: w.fetchImpl, log: c.log });
  const all = c.lines.join('\n') + JSON.stringify(summary);
  for (const s of w.secrets) assert.ok(!all.includes(s), 'a credential leaked into the output');
});

test('WRONG CASE: the out-of-scope call succeeds (agent over-permitted) -> exit 1', async () => {
  const w = fakeWorld({ usersStatus: 200 });
  const c = capture();
  const { exitCode } = await run({ env, fetchImpl: w.fetchImpl, log: c.log });
  assert.equal(exitCode, 1);
  assert.ok(c.lines.some((l) => l.includes('NOT as designed')));
});

test('WRONG CASE: a write role in the token -> refused before any Graph call', async () => {
  const w = fakeWorld({ roles: ['AccessReview.Read.All', 'User.ReadWrite.All'] });
  const c = capture();
  const { exitCode } = await run({ env, fetchImpl: w.fetchImpl, log: c.log });
  assert.equal(exitCode, 3);
  assert.equal(w.seen.filter((s) => s.url.startsWith('https://graph.microsoft.com/')).length, 0);
});

test('WRONG CASE: a token for another app (the blueprint) -> refused', async () => {
  const w = fakeWorld({ azp: BLUEPRINT });
  const c = capture();
  const { exitCode } = await run({ env, fetchImpl: w.fetchImpl, log: c.log });
  assert.equal(exitCode, 3);
});

test('setup errors stop with exit 2 and change nothing', async () => {
  const c = capture();
  const r1 = await run({ env: { ...env, ACTIONS_ID_TOKEN_REQUEST_URL: '' }, fetchImpl: fakeWorld().fetchImpl, log: c.log });
  assert.equal(r1.exitCode, 2);
  const r2 = await run({ env: { ...env, AGENT_APP_ID: BLUEPRINT }, fetchImpl: fakeWorld().fetchImpl, log: c.log });
  assert.equal(r2.exitCode, 2);
  const r3 = await run({ env: { ...env, AGENT_BLUEPRINT_APP_ID: '66666666-6666-6666-6666-666666666666' }, fetchImpl: fakeWorld().fetchImpl, log: c.log });
  assert.equal(r3.exitCode, 2, 'a refused token request is a setup error');
});

test('lifetime check: a token longer than 90 minutes is flagged', () => {
  const s = readSettings(env);
  assert.equal(checkToken({ azp: AGENT, roles: [], iat: now, exp: now + 3599 }, s).lifetimeOk, true);
  assert.equal(checkToken({ azp: AGENT, roles: [], iat: now, exp: now + 86400 }, s).lifetimeOk, false);
  assert.equal(decodeClaims(jwt({ a: 1 })).a, 1);
});
