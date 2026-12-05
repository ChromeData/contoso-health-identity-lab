#!/usr/bin/env node
// =============================================================================
// lab/apps/lab-results-api/caller.mjs - "contoso-lab-results-poller" (ADR 0044)
// -----------------------------------------------------------------------------
// Client credentials grant with a CERTIFICATE assertion (no client secret):
//   1. sign a 5-minute JWT (PS256; iss = sub = the caller's client id, aud =
//      the tenant's token endpoint, x5t#S256 = the certificate's SHA-256
//      thumbprint) with the private key from a file on this PC;
//   2. POST it to the token endpoint, scope api://<api>/.default;
//   3. call the API with the app-only token.
// It prints the status codes and the token's claims that matter, never the
// token or the key.
//
// Settings (environment): LAB_API_TENANT_ID, LAB_CALLER_CLIENT_ID,
//   LAB_API_SCOPE (api://<api client id>/.default), LAB_CALLER_KEY (path to
//   the PEM private key), LAB_CALLER_CERT (path to the PEM certificate),
//   LAB_API_URL (default http://127.0.0.1:26010/lab-results).
// Flags: --scope <scope>   ask for a token to ANOTHER resource (the
//          wrong-audience refusal), --save-token <file> / --use-token <file>
//          (the expired-token refusal: replay a saved token after it expired;
//          the file is deleted after use).
// =============================================================================
import { createSign, createHash, randomUUID, X509Certificate, createPrivateKey, constants } from 'node:crypto';
import { readFileSync, writeFileSync, unlinkSync } from 'node:fs';

export function clientAssertion({ tenantId, clientId, privateKeyPem, certificatePem, certificateDer, nowSeconds = Math.floor(Date.now() / 1000) }) {
  const der = certificateDer || new X509Certificate(certificatePem).raw;
  const x5tS256 = createHash('sha256').update(der).digest('base64url');
  // Learn "certificate credentials": alg PS256 (PSS padding), x5t#S256.
  const header = { alg: 'PS256', typ: 'JWT', 'x5t#S256': x5tS256 };
  const payload = {
    aud: `https://login.microsoftonline.com/${tenantId}/oauth2/v2.0/token`,
    iss: clientId,
    sub: clientId,
    jti: randomUUID(),
    nbf: nowSeconds,
    iat: nowSeconds,
    exp: nowSeconds + 300,
  };
  const enc = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
  const data = `${enc(header)}.${enc(payload)}`;
  const sig = createSign('RSA-SHA256').update(data)
    .sign({ key: createPrivateKey(privateKeyPem), padding: constants.RSA_PKCS1_PSS_PADDING, saltLength: 32 })
    .toString('base64url');
  return `${data}.${sig}`;
}

export async function getToken({ tenantId, clientId, scope, assertion, fetchImpl = fetch }) {
  const res = await fetchImpl(`https://login.microsoftonline.com/${tenantId}/oauth2/v2.0/token`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      client_id: clientId,
      scope,
      client_assertion_type: 'urn:ietf:params:oauth:client-assertion-type:jwt-bearer',
      client_assertion: assertion,
      grant_type: 'client_credentials',
    }).toString(),
  });
  const body = await res.json().catch(() => ({}));
  return { status: res.status, token: body.access_token || null, error: body.error || null, codes: body.error_codes || [] };
}

export const claimsOf = (jwt) => JSON.parse(Buffer.from(String(jwt).split('.')[1], 'base64url').toString('utf8'));

if (process.argv[1]?.endsWith('caller.mjs')) {
  const arg = (n) => { const i = process.argv.indexOf(n); return i > 0 ? process.argv[i + 1] : null; };
  const env = process.env;
  const tenantId = env.LAB_API_TENANT_ID;
  const clientId = env.LAB_CALLER_CLIENT_ID;
  const scope = arg('--scope') || env.LAB_API_SCOPE;
  const apiUrl = env.LAB_API_URL || 'http://127.0.0.1:26010/lab-results';
  let token = null;
  if (arg('--use-token')) {
    token = readFileSync(arg('--use-token'), 'utf8').trim();
    unlinkSync(arg('--use-token'));
    console.log('Using a saved token (file deleted).');
  } else {
    const assertion = clientAssertion({ tenantId, clientId, privateKeyPem: readFileSync(env.LAB_CALLER_KEY, 'utf8'), certificatePem: readFileSync(env.LAB_CALLER_CERT, 'utf8') });
    const t = await getToken({ tenantId, clientId, scope, assertion });
    if (!t.token) {
      console.log(`Token REFUSED by Entra: HTTP ${t.status} ${t.error} ${JSON.stringify(t.codes)}`);
      process.exit(1);
    }
    token = t.token;
    const c = claimsOf(token);
    console.log(`Token: aud ${c.aud}, azp ${c.azp}, roles [${(c.roles || []).join(', ')}], idtyp ${c.idtyp}, lifetime ${c.exp - c.iat} s`);
    if (arg('--save-token')) { writeFileSync(arg('--save-token'), token, { mode: 0o600 }); console.log(`Saved for the expiry demo: ${arg('--save-token')}`); }
  }
  const r = await fetch(apiUrl, { headers: { Authorization: `Bearer ${token}` } });
  const body = await r.json().catch(() => ({}));
  console.log(`API: HTTP ${r.status} ${r.status === 200 ? `${body.value.length} results` : `${body.error}: ${body.error_description}`}`);
  process.exit(r.status === 200 ? 0 : 1);
}
