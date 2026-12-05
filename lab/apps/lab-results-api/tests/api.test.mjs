// Offline tests for the lab's protected API and its caller (ADR 0044). A key
// pair made in the test plays Entra's signing key; the JWKS is served from
// memory. No network, no tenant.
//   node --test lab/apps/lab-results-api/tests/api.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import { generateKeyPairSync, createSign, createHmac, createHash, verify as cverify, constants } from 'node:crypto';
import { validateToken, makeKeyStore, TokenError } from '../validate.mjs';
import { createServer, REQUIRED_ROLE } from '../server.mjs';
import { clientAssertion, getToken } from '../caller.mjs';

const TENANT = '22222222-2222-2222-2222-222222222222';
const API = '77777777-7777-7777-7777-777777777777';
const CALLER = '88888888-8888-8888-8888-888888888888';
const NOW = 1800000000;

const { publicKey, privateKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
const other = generateKeyPairSync('rsa', { modulusLength: 2048 });
const jwk = { ...publicKey.export({ format: 'jwk' }), kid: 'kid-1', use: 'sig' };

const enc = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
function sign(claims, { kid = 'kid-1', alg = 'RS256', key = privateKey } = {}) {
  const data = `${enc({ typ: 'JWT', alg, kid })}.${enc(claims)}`;
  return `${data}.${createSign('RSA-SHA256').update(data).sign(key).toString('base64url')}`;
}
const good = (over = {}) => ({
  aud: API, iss: `https://login.microsoftonline.com/${TENANT}/v2.0`, tid: TENANT, azp: CALLER,
  roles: [REQUIRED_ROLE], idtyp: 'app', iat: NOW - 60, nbf: NOW - 60, exp: NOW + 3540, ...over,
});

let jwksFetches = 0;
const keyStore = () => makeKeyStore(async () => { jwksFetches++; return { keys: [jwk] }; }, { now: () => NOW * 1000 });
const cfg = (over = {}) => ({ tenantId: TENANT, audience: API, requiredRole: REQUIRED_ROLE, allowedCallers: [CALLER], keyStore: keyStore(), nowSeconds: () => NOW, ...over });

async function refused(token, status, why, c = cfg()) {
  await assert.rejects(validateToken(token, c), (e) => e instanceof TokenError && e.status === status && why.test(e.message), `expected ${status} ${why}`);
}

test('a good app-only token with the role is accepted', async () => {
  const r = await validateToken(sign(good()), cfg());
  assert.equal(r.caller, CALLER);
});

test('WRONG CASE: wrong audience (a Graph token sent to the API) -> 401', () => refused(sign(good({ aud: 'https://graph.microsoft.com' })), 401, /audience/));
test('WRONG CASE: missing role -> 403', () => refused(sign(good({ roles: [] })), 403, /role/));
test('WRONG CASE: expired token -> 401', () => refused(sign(good({ exp: NOW - 120 })), 401, /expired/));
test('WRONG CASE: not valid yet -> 401', () => refused(sign(good({ nbf: NOW + 600 })), 401, /not valid yet/));
test('WRONG CASE: another tenant as issuer -> 401', () => refused(sign(good({ iss: 'https://login.microsoftonline.com/33333333-3333-3333-3333-333333333333/v2.0' })), 401, /issuer/));
test('WRONG CASE: v1 issuer form (sts.windows.net) -> 401', () => refused(sign(good({ iss: `https://sts.windows.net/${TENANT}/` })), 401, /issuer/));
test('WRONG CASE: signed by a key the tenant never published -> 401', () => refused(sign(good(), { key: other.privateKey }), 401, /signature/));
test('WRONG CASE: unknown kid -> 401 after ONE key refresh', async () => {
  jwksFetches = 0;
  await refused(sign(good(), { kid: 'kid-unknown' }), 401, /not published/);
  assert.equal(jwksFetches, 2, 'first load plus exactly one refresh');
});
test('WRONG CASE: tampered payload (role added after signing) -> 401', async () => {
  const t = sign(good({ roles: [] })).split('.');
  t[1] = enc(good());
  await refused(t.join('.'), 401, /signature/);
});
test('WRONG CASE: alg none -> 401', () => refused(`${enc({ alg: 'none', kid: 'kid-1' })}.${enc(good())}.`, 401, /none refused/));
test('WRONG CASE: HS256 "signed" with the public key as a secret -> 401', async () => {
  const data = `${enc({ alg: 'HS256', kid: 'kid-1' })}.${enc(good())}`;
  const mac = createHmac('sha256', publicKey.export({ format: 'pem', type: 'spki' })).update(data).digest('base64url');
  await refused(`${data}.${mac}`, 401, /HS256 refused/);
});
test('WRONG CASE: a user delegated token (scp, idtyp user) -> 403', () => refused(sign(good({ idtyp: 'user', scp: 'Results.Read' })), 403, /app-only/));
test('WRONG CASE: a caller not on the allowed list -> 403', () => refused(sign(good({ azp: '99999999-9999-9999-9999-999999999999' })), 403, /allowed list/));
test('not a JWT -> 401', () => refused('abc', 401, /not a JWT/));

// ---- HTTP -------------------------------------------------------------------
async function withServer(fn) {
  const lines = [];
  const srv = createServer(cfg(), (l) => lines.push(l));
  await new Promise((r) => srv.listen(0, '127.0.0.1', r));
  const base = `http://127.0.0.1:${srv.address().port}`;
  try { await fn(base, lines); } finally { srv.close(); }
}

test('HTTP: 200 with a good token, 401 + WWW-Authenticate without one, the token never logged', async () => {
  await withServer(async (base, lines) => {
    const tok = sign(good());
    const ok = await fetch(`${base}/lab-results`, { headers: { Authorization: `Bearer ${tok}` } });
    assert.equal(ok.status, 200);
    assert.equal((await ok.json()).value.length, 2);
    const no = await fetch(`${base}/lab-results`);
    assert.equal(no.status, 401);
    assert.match(no.headers.get('www-authenticate'), /Bearer/);
    const bad = await fetch(`${base}/lab-results`, { headers: { Authorization: `Bearer ${sign(good({ roles: [] }))}` } });
    assert.equal(bad.status, 403);
    assert.match(bad.headers.get('www-authenticate'), /insufficient_scope/);
    assert.ok(!lines.join('\n').includes(tok), 'the token must never be logged');
    assert.equal((await fetch(`${base}/health`)).status, 200);
  });
});

// ---- the caller's client assertion -------------------------------------------
test('caller: PS256 assertion, x5t#S256 of the certificate, 5-minute life, aud = token endpoint', () => {
  const der = Buffer.from('a stand-in for the certificate DER bytes');
  const a = clientAssertion({ tenantId: TENANT, clientId: CALLER, privateKeyPem: privateKey.export({ format: 'pem', type: 'pkcs8' }), certificateDer: der, nowSeconds: NOW });
  const [h, p, s] = a.split('.');
  const header = JSON.parse(Buffer.from(h, 'base64url'));
  const claims = JSON.parse(Buffer.from(p, 'base64url'));
  assert.equal(header.alg, 'PS256');
  assert.equal(header['x5t#S256'], createHash('sha256').update(der).digest('base64url'));
  assert.equal(claims.aud, `https://login.microsoftonline.com/${TENANT}/oauth2/v2.0/token`);
  assert.equal(claims.iss, CALLER);
  assert.equal(claims.sub, CALLER);
  assert.equal(claims.exp - claims.nbf, 300);
  assert.ok(cverify('RSA-SHA256', Buffer.from(`${h}.${p}`), { key: publicKey, padding: constants.RSA_PKCS1_PSS_PADDING, saltLength: 32 }, Buffer.from(s, 'base64url')));
});

test('caller: the token request is client credentials with an assertion, never a client_secret', async () => {
  let form;
  const fake = async (url, init) => { form = new URLSearchParams(init.body); return { status: 200, json: async () => ({ access_token: 'x.y.z' }) }; };
  const r = await getToken({ tenantId: TENANT, clientId: CALLER, scope: `api://${API}/.default`, assertion: 'A.B.C', fetchImpl: fake });
  assert.equal(r.status, 200);
  assert.equal(form.get('grant_type'), 'client_credentials');
  assert.equal(form.get('client_assertion_type'), 'urn:ietf:params:oauth:client-assertion-type:jwt-bearer');
  assert.equal(form.get('client_secret'), null);
  assert.equal(form.get('scope'), `api://${API}/.default`);
});
