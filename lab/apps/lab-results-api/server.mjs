#!/usr/bin/env node
// =============================================================================
// lab/apps/lab-results-api/server.mjs - "Contoso Lab Results Feed API" (ADR 0044)
// -----------------------------------------------------------------------------
// A tiny protected API on the operator's PC: http://127.0.0.1:26010
//   GET /health        no token needed
//   GET /lab-results   needs an app-only Entra token with LabResults.Read.All
// It binds to 127.0.0.1 only, serves synthetic data, and logs one line per
// request (caller, result) - never the token.
//
// Settings (environment, ids only - terraform output api_settings):
//   LAB_API_TENANT_ID, LAB_API_AUDIENCE (the API's client id),
//   LAB_API_ALLOWED_CALLERS (comma list of caller client ids, optional),
//   LAB_API_PORT (default 26010)
// =============================================================================
import http from 'node:http';
import { makeKeyStore, validateToken, TokenError } from './validate.mjs';

export const REQUIRED_ROLE = 'LabResults.Read.All';

const SAMPLE = [
  { id: 'LR-0001', patient: 'synthetic-0001', test: 'CBC', status: 'final', resulted: '2027-01-04T08:12:00Z' },
  { id: 'LR-0002', patient: 'synthetic-0002', test: 'BMP', status: 'preliminary', resulted: '2027-01-04T09:40:00Z' },
];

export function createServer(cfg, log = (line) => console.log(line)) {
  return http.createServer(async (req, res) => {
    const send = (status, body, headers = {}) => {
      res.writeHead(status, { 'Content-Type': 'application/json', ...headers });
      res.end(JSON.stringify(body));
    };
    const url = new URL(req.url, 'http://127.0.0.1');
    if (req.method === 'GET' && url.pathname === '/health') return send(200, { ok: true });
    if (req.method !== 'GET' || url.pathname !== '/lab-results') return send(404, { error: 'not_found' });

    const auth = req.headers.authorization || '';
    const m = /^Bearer\s+(\S+)$/i.exec(auth);
    if (!m) {
      log(`${new Date().toISOString()} 401 no bearer token`);
      return send(401, { error: 'invalid_request' }, { 'WWW-Authenticate': 'Bearer realm="lab-results", error="invalid_request"' });
    }
    try {
      const who = await validateToken(m[1], { ...cfg, requiredRole: REQUIRED_ROLE });
      log(`${new Date().toISOString()} 200 caller=${who.caller}`);
      return send(200, { value: SAMPLE });
    } catch (e) {
      if (!(e instanceof TokenError)) {
        log(`${new Date().toISOString()} 500 ${e.message}`);
        return send(500, { error: 'server_error' });
      }
      log(`${new Date().toISOString()} ${e.status} ${e.message}`);
      return send(e.status, { error: e.code, error_description: e.message },
        { 'WWW-Authenticate': `Bearer realm="lab-results", error="${e.code}", error_description="${e.message.replace(/"/g, "'")}"` });
    }
  });
}

// CLI
if (process.argv[1]?.endsWith('server.mjs')) {
  const tenantId = process.env.LAB_API_TENANT_ID || '';
  const audience = process.env.LAB_API_AUDIENCE || '';
  if (!/^[0-9a-f-]{36}$/i.test(tenantId) || !/^[0-9a-f-]{36}$/i.test(audience)) {
    console.error('Set LAB_API_TENANT_ID and LAB_API_AUDIENCE (terraform output api_settings).');
    process.exit(2);
  }
  const keyStore = makeKeyStore(async () => {
    const r = await fetch(`https://login.microsoftonline.com/${tenantId}/discovery/v2.0/keys`);
    if (r.status !== 200) throw new Error(`JWKS fetch failed: HTTP ${r.status}`);
    return r.json();
  });
  const allowedCallers = (process.env.LAB_API_ALLOWED_CALLERS || '').split(',').map((s) => s.trim()).filter(Boolean);
  const port = Number(process.env.LAB_API_PORT || 26010);
  createServer({ tenantId, audience, allowedCallers, keyStore }).listen(port, '127.0.0.1', () => {
    console.log(`Lab Results Feed API on http://127.0.0.1:${port} (audience ${audience})`);
  });
}
