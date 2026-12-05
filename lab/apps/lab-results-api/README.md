# Contoso Lab Results Feed API and its poller (chapter 29, ADR 0044)

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Status: built and tested with mocks (`tests/api.test.mjs`), not run against a tenant.

A tiny protected API and the application that calls it, with no user. No dependency: Node 20 or later.

| File | What it does |
|---|---|
| `validate.mjs` | Checks an Entra v2.0 app-only access token: RS256, key from the tenant's JWKS, signature, issuer, audience, expiry, app-only, role, allowed caller |
| `server.mjs` | The API on `http://127.0.0.1:26010`: `GET /lab-results` (token needed), `GET /health`. Synthetic data. Logs the caller and the result, never the token |
| `caller.mjs` | The poller: a PS256 certificate assertion, the client credentials grant, the call. Flags for the refusal demos: `--scope`, `--save-token`, `--use-token` |

The Entra side is `lab/terraform/modules/app-to-app`. The steps are in `demo/walkdown/29-access-between-applications.md`.

## Test offline

```
node --test lab/apps/lab-results-api/tests/api.test.mjs
```
