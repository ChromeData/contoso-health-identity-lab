// =============================================================================
// lab/apps/lab-results-api/validate.mjs - the API's token check (ADR 0044)
// -----------------------------------------------------------------------------
// Checks an Entra v2.0 access token for an app-only call, in this order, and
// stops at the first failure:
//   1. shape: three base64url parts, a JSON header
//   2. algorithm: RS256 only (refuses "none", HS256 and anything else, so a
//      token "signed" with the public key as an HMAC secret cannot pass)
//   3. key: the header's kid is in the tenant's published keys (JWKS); an
//      unknown kid triggers ONE refresh of the keys (Entra rolls them)
//   4. signature: RSASSA-PKCS1-v1_5 SHA-256 over header.payload
//   5. issuer:   https://login.microsoftonline.com/<tenant>/v2.0, and tid
//   6. audience: the API's client id
//   7. time:     exp in the future and nbf in the past, 60 s clock skew
//   8. app-only: idtyp "app" and no scp (a user's delegated token is refused)
//   9. role:     roles contains the required app role
//  10. caller:   azp in the allowed callers, when a list is given
// 1 to 7 fail with 401 (invalid_token); 8 to 10 with 403 (insufficient
// rights). No dependency: Node's crypto verifies with the JWK directly.
// =============================================================================
import { createPublicKey, verify as cryptoVerify } from 'node:crypto';

export class TokenError extends Error {
  constructor(status, code, description) {
    super(description);
    this.status = status;
    this.code = code;
  }
}

const b64json = (part) => JSON.parse(Buffer.from(part, 'base64url').toString('utf8'));

export function makeKeyStore(fetchJwks, { maxAgeMs = 60 * 60 * 1000, now = () => Date.now() } = {}) {
  let keys = null;
  let fetchedAt = 0;
  async function load() {
    const jwks = await fetchJwks();
    keys = new Map((jwks.keys || []).filter((k) => k.kid && k.kty === 'RSA').map((k) => [k.kid, k]));
    fetchedAt = now();
  }
  return {
    async get(kid) {
      if (!keys || now() - fetchedAt > maxAgeMs) await load();
      if (!keys.has(kid)) await load(); // one refresh: Entra rolls its keys
      return keys.get(kid) || null;
    },
  };
}

export async function validateToken(token, cfg) {
  const { tenantId, audience, requiredRole, allowedCallers = [], keyStore, nowSeconds = () => Math.floor(Date.now() / 1000), skewSeconds = 60 } = cfg;
  const parts = String(token || '').split('.');
  if (parts.length !== 3) throw new TokenError(401, 'invalid_token', 'not a JWT');
  let header;
  let claims;
  try {
    header = b64json(parts[0]);
    claims = b64json(parts[1]);
  } catch {
    throw new TokenError(401, 'invalid_token', 'token is not readable JSON');
  }
  if (header.alg !== 'RS256') throw new TokenError(401, 'invalid_token', `algorithm ${header.alg} refused (RS256 only)`);
  const jwk = await keyStore.get(header.kid);
  if (!jwk) throw new TokenError(401, 'invalid_token', 'signing key not published by the tenant');
  const ok = cryptoVerify('RSA-SHA256', Buffer.from(`${parts[0]}.${parts[1]}`), createPublicKey({ key: jwk, format: 'jwk' }), Buffer.from(parts[2], 'base64url'));
  if (!ok) throw new TokenError(401, 'invalid_token', 'signature does not verify');

  const issuer = `https://login.microsoftonline.com/${tenantId}/v2.0`;
  if (claims.iss !== issuer || claims.tid !== tenantId) throw new TokenError(401, 'invalid_token', 'issuer is not this tenant');
  if (claims.aud !== audience) throw new TokenError(401, 'invalid_token', `audience ${claims.aud} is not this API`);
  const now = nowSeconds();
  if (!(Number(claims.exp) > now - skewSeconds)) throw new TokenError(401, 'invalid_token', 'token expired');
  if (claims.nbf !== undefined && Number(claims.nbf) > now + skewSeconds) throw new TokenError(401, 'invalid_token', 'token not valid yet');

  if (claims.idtyp !== 'app' || claims.scp) throw new TokenError(403, 'insufficient_scope', 'app-only token required (no user, no delegated scope)');
  const roles = Array.isArray(claims.roles) ? claims.roles : [];
  if (!roles.includes(requiredRole)) throw new TokenError(403, 'insufficient_scope', `role ${requiredRole} missing`);
  if (allowedCallers.length && !allowedCallers.includes(claims.azp)) throw new TokenError(403, 'insufficient_scope', 'caller is not on the allowed list');
  return { caller: claims.azp, roles, expiresAt: claims.exp };
}
