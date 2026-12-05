#!/usr/bin/env node
// =============================================================================
// lab/agents/access-review-assistant/agent.mjs
// -----------------------------------------------------------------------------
// The runtime of "Contoso Access Review Assistant" (ADR 0040). It runs as one
// GitHub Actions job (.github/workflows/agent-runtime.yml) in the protected
// environment `agent-runtime`, so each run waits for a person to approve it.
//
// What it proves, in one run:
//   1. The agent gets its OWN token with NO stored secret:
//        GitHub OIDC token -> T1 (blueprint, fmi_path = agent) -> TR (agent).
//   2. With that token it calls the ONE API it is for and gets 200:
//        GET /v1.0/identityGovernance/accessReviews/definitions
//   3. One step outside its permission it is refused (403):
//        GET /v1.0/users
//   It never prints a token. Its summary (agent-run.json) holds status codes,
//   the token's claims that matter (subject, roles, lifetime) and no secret.
//
// Exit codes: 0 = both results as designed; 1 = a call did not give the
// designed result (for example /users returned 200: the agent has too much);
// 2 = setup error (missing setting, token request refused);
// 3 = refused BEFORE any Graph call because the token carries a role outside
//     the allow-list (the agent will not act with more than it was given).
//
// No dependency: Node 20+ (global fetch). Tests: tests/agent.test.mjs.
// =============================================================================

export const EXCHANGE_SCOPE = 'api://AzureADTokenExchange/.default';
export const GRAPH_SCOPE = 'https://graph.microsoft.com/.default';
export const IN_SCOPE_URL = 'https://graph.microsoft.com/v1.0/identityGovernance/accessReviews/definitions?$top=5&$select=id,displayName,status';
export const OUT_OF_SCOPE_URL = 'https://graph.microsoft.com/v1.0/users?$top=1&$select=id';
// Entra's default access-token lifetime is a random value of 60 to 90
// minutes (Learn, "Access tokens"). Anything longer is reported.
export const MAX_TOKEN_SECONDS = 90 * 60;

const GUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export function readSettings(env) {
  const s = {
    tenantId: env.AGENT_TENANT_ID || '',
    blueprintAppId: env.AGENT_BLUEPRINT_APP_ID || '',
    agentAppId: env.AGENT_APP_ID || '',
    allowedRoles: (env.AGENT_ALLOWED_ROLES || 'AccessReview.Read.All').split(',').map((r) => r.trim()).filter(Boolean),
  };
  for (const k of ['tenantId', 'blueprintAppId', 'agentAppId']) {
    if (!GUID.test(s[k])) throw new SetupError(`setting ${k} is missing or not a GUID`);
  }
  if (s.blueprintAppId.toLowerCase() === s.agentAppId.toLowerCase()) {
    throw new SetupError('the agent app id equals the blueprint app id: the token must belong to the agent identity');
  }
  return s;
}

export class SetupError extends Error {}

// Claims only, for the self-check and the summary. The signature is not
// checked here: a Graph token is for Graph, which checks it.
export function decodeClaims(jwt) {
  const parts = String(jwt).split('.');
  if (parts.length < 2) throw new SetupError('token is not a JWT');
  return JSON.parse(Buffer.from(parts[1], 'base64url').toString('utf8'));
}

// GitHub's documented OIDC request: ACTIONS_ID_TOKEN_REQUEST_URL with the
// request token as a bearer, &audience=<aud>.
export async function githubOidcToken(env, fetchImpl) {
  const url = env.ACTIONS_ID_TOKEN_REQUEST_URL;
  const bearer = env.ACTIONS_ID_TOKEN_REQUEST_TOKEN;
  if (!url || !bearer) throw new SetupError('no GitHub OIDC request URL: run inside the agent-runtime workflow (permissions: id-token: write)');
  const res = await fetchImpl(`${url}&audience=${encodeURIComponent('api://AzureADTokenExchange')}`, {
    headers: { Authorization: `Bearer ${bearer}` },
  });
  if (res.status !== 200) throw new SetupError(`GitHub OIDC token request failed: HTTP ${res.status}`);
  const body = await res.json();
  if (!body.value) throw new SetupError('GitHub OIDC response has no token');
  return body.value;
}

async function tokenRequest(fetchImpl, tenantId, form) {
  const res = await fetchImpl(`https://login.microsoftonline.com/${tenantId}/oauth2/v2.0/token`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams(form).toString(),
  });
  const body = await res.json().catch(() => ({}));
  if (res.status !== 200 || !body.access_token) {
    // error + error_codes only: the description can echo request data.
    throw new SetupError(`token request for ${form.client_id} refused: HTTP ${res.status} ${body.error || ''} ${JSON.stringify(body.error_codes || [])}`.trim());
  }
  return body;
}

// Learn, "Agent autonomous app OAuth flow": step 1 T1 as the blueprint, step 2
// the resource token as the agent identity with T1 as its assertion.
export async function agentToken(settings, federatedToken, fetchImpl) {
  const t1 = await tokenRequest(fetchImpl, settings.tenantId, {
    client_id: settings.blueprintAppId,
    scope: EXCHANGE_SCOPE,
    fmi_path: settings.agentAppId,
    client_assertion_type: 'urn:ietf:params:oauth:client-assertion-type:jwt-bearer',
    client_assertion: federatedToken,
    grant_type: 'client_credentials',
  });
  const tr = await tokenRequest(fetchImpl, settings.tenantId, {
    client_id: settings.agentAppId,
    scope: GRAPH_SCOPE,
    client_assertion_type: 'urn:ietf:params:oauth:client-assertion-type:jwt-bearer',
    client_assertion: t1.access_token,
    grant_type: 'client_credentials',
  });
  return tr.access_token;
}

export function checkToken(claims, settings) {
  const roles = Array.isArray(claims.roles) ? claims.roles : [];
  const extra = roles.filter((r) => !settings.allowedRoles.includes(r));
  const subjectApp = claims.azp || claims.appid || '';
  const lifetime = Number(claims.exp) - Number(claims.iat);
  return {
    subjectApp,
    subjectIsAgent: subjectApp.toLowerCase() === settings.agentAppId.toLowerCase(),
    roles,
    extraRoles: extra,
    appOnly: claims.idtyp === 'app' || !claims.scp,
    lifetimeSeconds: lifetime,
    lifetimeOk: Number.isFinite(lifetime) && lifetime > 0 && lifetime <= MAX_TOKEN_SECONDS,
  };
}

async function graphGet(fetchImpl, url, token) {
  const res = await fetchImpl(url, { headers: { Authorization: `Bearer ${token}` } });
  const body = await res.json().catch(() => ({}));
  return { status: res.status, errorCode: body?.error?.code || null, count: Array.isArray(body.value) ? body.value.length : null };
}

export async function run({ env = process.env, fetchImpl = globalThis.fetch, log = console.log } = {}) {
  let settings;
  let token;
  try {
    settings = readSettings(env);
    const federated = await githubOidcToken(env, fetchImpl);
    token = await agentToken(settings, federated, fetchImpl);
  } catch (e) {
    if (e instanceof SetupError) { log(`SETUP: ${e.message}`); return { exitCode: 2, summary: { error: e.message } }; }
    throw e;
  }

  const check = checkToken(decodeClaims(token), settings);
  const summary = { token: check, calls: [] };
  log(`Token: subject app ${check.subjectApp} (agent identity: ${check.subjectIsAgent}), roles [${check.roles.join(', ')}], app-only ${check.appOnly}, lifetime ${check.lifetimeSeconds} s`);

  if (!check.subjectIsAgent) {
    log('REFUSED: the token does not belong to the agent identity. No Graph call made.');
    return { exitCode: 3, summary };
  }
  if (check.extraRoles.length) {
    log(`REFUSED: the token carries roles outside the allow-list: ${check.extraRoles.join(', ')}. No Graph call made. Remove the grant (modules/agent-runtime) before the agent runs again.`);
    return { exitCode: 3, summary };
  }

  const inScope = await graphGet(fetchImpl, IN_SCOPE_URL, token);
  summary.calls.push({ call: 'GET /identityGovernance/accessReviews/definitions', expected: 200, ...inScope });
  log(`In scope:  GET /identityGovernance/accessReviews/definitions -> ${inScope.status}${inScope.count !== null ? ` (${inScope.count} definitions)` : ''}`);

  const outOfScope = await graphGet(fetchImpl, OUT_OF_SCOPE_URL, token);
  summary.calls.push({ call: 'GET /users', expected: 403, ...outOfScope });
  log(`Out of scope: GET /users -> ${outOfScope.status}${outOfScope.errorCode ? ` ${outOfScope.errorCode}` : ''}`);

  const asDesigned = inScope.status === 200 && outOfScope.status === 403;
  if (!check.lifetimeOk) log(`NOTE: token lifetime ${check.lifetimeSeconds} s is outside 1 to ${MAX_TOKEN_SECONDS} s.`);
  log(asDesigned ? 'RESULT: as designed (200 in scope, 403 one step outside).' : 'RESULT: NOT as designed. Read the two status codes above.');
  return { exitCode: asDesigned ? 0 : 1, summary };
}

// CLI
if (import.meta.url === `file://${process.argv[1]}` || process.argv[1]?.endsWith('agent.mjs')) {
  const { writeFileSync } = await import('node:fs');
  const { exitCode, summary } = await run();
  writeFileSync(process.env.AGENT_SUMMARY_PATH || 'agent-run.json', JSON.stringify({ ranAtUtc: new Date().toISOString(), exitCode, ...summary }, null, 2));
  process.exit(exitCode);
}
