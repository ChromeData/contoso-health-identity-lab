# ADR 0044: Access between applications, with no user

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** Accepted (lab). BUILT: `modules/app-to-app` (behind `enable_app_to_app`, off; `terraform test` 9 of 9), the API and caller `lab/apps/lab-results-api/` (`node --test` 18 of 18; the server and a real openssl certificate assertion were also started on this PC with no tenant: `/health` 200, no token 401), the alarm `lab/kql/api-token-unexpected-client.kql` (KqlLite 5 of 5; emulator cases written, not run). Not run in a tenant.
- **Date:** 2026-12-05
- **Builds on:** ADR 0004 and 0024 (workload identities with no secret), ADR 0018 (NHI owners), nhi-standard N1 to N7
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.

## Context

Every app in the lab so far signs PEOPLE in (Clinic Lab Results uses the authorization code flow with PKCE; Okta federates through Entra). The lab does not show one application calling another with no user present: the client credentials grant, app roles instead of delegated scopes, and an API that checks the token itself. This is the most common machine-to-machine pattern in a hospital (an interface engine polling a results feed).

## Options considered

**Caller credential:**

1. **Client secret.** Rejected: nhi-standard N2; the lab's app management policy blocks new secrets (ADR 0018).
2. **Certificate (chosen for the walk-down).** A 30-day self-signed certificate made on the PC with openssl; only the public part goes to Entra and to Terraform. The private key is a file in the operator's profile (`~/.contoso-operator`, mode 600): a stored credential, accepted for the walk-down only (nhi-standard row).
3. **Federated credential.** Supported by the module (`caller_credential.kind = "federated"`, exact issuer and subject). The best choice wherever the caller runs on a platform that issues tokens (GitHub Actions, Kubernetes, another cloud).
4. **Managed identity.** The production answer if the caller runs in Azure. Not used: it needs an Azure host (money).

**Where the API runs:** on the operator's PC (`http://127.0.0.1:26010`, Node, no dependency). $0. An Azure App Service would add cost and nothing to the identity story.

**Who checks the role:** both. Entra refuses a token to a client with no role, because the API's service principal requires assignment (AADSTS501051). The API checks the role too, because that setting can be switched off in the portal.

## Decision

| Piece | Rule |
|---|---|
| API registration | One application app role, `LabResults.Read.All` (fixed id); v2 access tokens; identifier `api://<client id>`; service principal with assignment required |
| Caller registration | Declares the role; the role is granted by an app role assignment in code (the admin consent); certificate of at most 30 days or an exact federated credential; never a secret |
| Token request | Client credentials, `scope = api://<api>/.default`, `client_assertion` = a 5-minute PS256 JWT with `x5t#S256` (Learn, certificate credentials) |
| API check | RS256 only; key from the tenant's JWKS by `kid` (one refresh for an unknown kid); signature; issuer `https://login.microsoftonline.com/<tenant>/v2.0` and `tid`; audience = the API's client id; `exp` and `nbf` with 60 s skew; app-only (`idtyp = app`, no `scp`); the role; the caller on the allowed list. 401 for 1 to 7, 403 for 8 to 10 |
| Refusals shown | Wrong audience (a Graph token sent to the API): 401. No role: Entra refuses the token (live), and the API refuses a token without the role (offline test). Expired: a saved token replayed after it expired: 401 |
| Alarm | Any other client asking for a token to the API, or the caller using a secret |

**Where it would run in Azure:** give the Function App or Container App a user-assigned managed identity; assign `LabResults.Read.All` to the MANAGED IDENTITY's service principal (the same `azuread_app_role_assignment`, another principal); get the token from the platform endpoint (no assertion, no key); delete the caller registration's certificate. Or keep the registration and add a federated credential that trusts the managed identity.

## Consequences

- The private key on the PC is the weak point. It expires in 30 days at most and is deleted at tear-down.
- `azp` allow-listing in the API duplicates Entra's assignment check on purpose.
- **Not run:** nothing here has reached a tenant.
- **verify (first run):** the token's `idtyp` claim is present in v2 app-only tokens for a single-tenant API (it is an optional claim in some docs; if absent, the API refuses with 403 and the claim must be added in token configuration).

## How it is measured

Fill after running.

| Measure | Source | Target |
|---|---|---|
| Approved caller | `caller.mjs` | Token roles `[LabResults.Read.All]`, API 200 |
| Unapproved caller | `caller.mjs` with its id | Entra AADSTS501051, no token |
| Wrong audience | `caller.mjs --scope https://graph.microsoft.com/.default` | API 401 audience |
| Expired | `--save-token`, then `--use-token` after expiry | API 401 expired |
| Alarm | Sentinel | 1 Medium for the unapproved caller |

## Revisit trigger

- The caller moves to Azure: managed identity, delete the certificate.
- A second caller or a second role.

## Amendment (2026-12-05, second review)

- **`idtyp` is asked for in code.** Learn's optional claims reference (ms.date 2026-07-22) lists `idtyp` as an optional access-token claim that the resource sets. `azuread_application.api` now has `optional_claims { access_token { name = "idtyp" } }`, pinned by the mocked test. The verify line above narrows to: the claim arrives with the value `app`.
- **One key on two apps.** The unapproved caller reuses the poller's certificate on purpose, for the refusal demo only (one key file authenticates as two applications). In production each application has its own key.

## Evidence

- `lab/terraform/modules/app-to-app/`, `tests/app_to_app.tftest.hcl`
- `lab/apps/lab-results-api/` (`validate.mjs`, `server.mjs`, `caller.mjs`, `tests/api.test.mjs`)
- `lab/kql/api-token-unexpected-client.kql`
- `demo/walkdown/29-access-between-applications.md`

## Sources (Microsoft Learn, read 2026-12-05)

- "Microsoft identity platform certificate credentials" (updated 2026-06-15): https://learn.microsoft.com/en-us/entra/identity-platform/certificate-credentials (PS256, x5t#S256, claims)
- "Azure Monitor Logs reference - AADServicePrincipalSignInLogs" (ms.date 2026-08-27): https://learn.microsoft.com/en-us/azure/azure-monitor/reference/tables/aadserviceprincipalsigninlogs
- verify before the run: "Microsoft identity platform and the OAuth 2.0 client credentials flow", "Access tokens" (claims, lifetime) and "Validate tokens" on Learn.
