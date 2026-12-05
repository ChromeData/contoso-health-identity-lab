# 29. Access between applications (no user)

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Day 20 · 1 h 30 min · cost: $0 (app registrations, app roles and the client credentials grant are in Entra ID Free; the API runs on this PC)

Status: built and tested with mocks, not run in a tenant ([ADR 0044](../../lab/docs/adr/0044-access-between-applications.md)).

## Ticket (open it first)

- **Summary:** Ch29: an application calls a protected API with its own certificate-signed token; three refusals
- **Priority:** Medium
- **Request:** Register the Lab Results Feed API and its poller in code, call the API with no user, and show a wrong audience, a missing role and an expired token refused.
- **Done when:** The poller gets 200; the unapproved caller gets no token; a Graph token gets 401 from the API; a saved token gets 401 after it expired.

## Must already exist

Chapter 21 (the pull-request flow), 25 (`enable_identity_additions_detections = true`: the alarm of step 10 deploys with this chapter's PR). Node 20+ on the PC. WSL with openssl.

## Steps

1. [PC, WSL] `openssl req -x509 -newkey rsa:2048 -keyout ~/.contoso-operator/poller.key -out ~/.contoso-operator/poller.crt -days 30 -nodes -subj "/CN=contoso-lab-results-poller"`, then `chmod 600 ~/.contoso-operator/poller.key`. → Two files; the key never leaves this folder. **LIVE**
2. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-29-app-to-app`: `enable_app_to_app = true`, the two owners, `app_to_app_create_unapproved_caller = true`, `app_to_app_caller_credential` = kind certificate, the CONTENT of `poller.crt`, today, today + 30 days. → The plan: 3 applications (the API, the approved poller and the unapproved caller) and their 3 service principals, 1 app role, 1 role assignment, 2 certificates, 0 secrets; the API asks for the `idtyp` claim (optional claims); the Sentinel rule "Unexpected client asks for a token to the lab API". The unapproved caller gets the poller's certificate on purpose, for the refusal demo only: in production each app has its own key. **LIVE**
3. [PC] Side by side: the portal and the code (table below). → Every row matches. **LIVE**
4. [PC] Terminal 1: `LAB_API_TENANT_ID=... LAB_API_AUDIENCE=... LAB_API_ALLOWED_CALLERS=<poller id> node lab/apps/lab-results-api/server.mjs` (ids from `terraform output app_to_app_settings`). → "Lab Results Feed API on http://127.0.0.1:26010". **LIVE**
5. [PC] Terminal 2: `node lab/apps/lab-results-api/caller.mjs --save-token ~/.contoso-operator/old-token` with `LAB_API_TENANT_ID`, `LAB_CALLER_CLIENT_ID`, `LAB_API_SCOPE`, `LAB_CALLER_KEY`, `LAB_CALLER_CERT`. → `roles [LabResults.Read.All], idtyp app`, `API: HTTP 200 2 results`. **LIVE**
6. [PC] The same with `--scope https://graph.microsoft.com/.default`. → `API: HTTP 401 invalid_token: audience ... is not this API`. **LIVE**
7. [PC] The same with `LAB_CALLER_CLIENT_ID` = the unapproved caller. → `Token REFUSED by Entra ... AADSTS501051` (no role, no token). **LIVE**
8. [PC] VS Code: `lab/apps/lab-results-api/tests/api.test.mjs`, "missing role -> 403". → Passes: the API refuses a token without the role even if Entra issued one. **LIVE (offline)**
9. 90 minutes later [PC]: `caller.mjs --use-token ~/.contoso-operator/old-token`. → `API: HTTP 401 invalid_token: token expired`; the file is deleted. **LIVE**
10. [PC] Entra > Sign-in logs > Service principal sign-ins. → The poller's sign-in, credential type client assertion; the unapproved caller's failure 501051. Next hour: Sentinel "Unexpected client asks for a token to the lab API", Medium. **LIVE**

### The same registration in the portal and in Terraform

| What | Entra admin center | `lab/terraform/modules/app-to-app/main.tf` |
|---|---|---|
| The API | App registrations > Contoso Lab Results Feed API | `azuread_application.api` |
| Its identifier | Expose an API > Application ID URI `api://<client id>` | `azuread_application_identifier_uri.api` |
| Token version | Manifest > `requestedAccessTokenVersion: 2` | `api { requested_access_token_version = 2 }` |
| The app role | App roles > Read lab results (application), value `LabResults.Read.All`, members Applications | `app_role { value = "LabResults.Read.All", allowed_member_types = ["Application"] }` |
| No role, no token | Enterprise applications > the API > Properties > Assignment required: Yes | `azuread_service_principal.api` `app_role_assignment_required = true` |
| The caller asks for the role | Poller > API permissions > the API > Application permissions > `LabResults.Read.All` | `required_resource_access { resource_access { type = "Role" } }` |
| Admin consent | API permissions > Granted for the tenant | `azuread_app_role_assignment.caller` |
| The credential | Poller > Certificates & secrets > Certificates (thumbprint, 30 days); Client secrets: none | `azuread_application_certificate.caller` |
| Owners | Owners: two admin accounts | `owners = var.owner_object_ids` |

## Say this (in your own words)

- No user is present: the poller proves who it is with a certificate-signed assertion, gets an app-only token with one role, and there is no client secret anywhere. (ADR 0044; Learn "certificate credentials", read 2026-12-05)
- The API checks the signature against the tenant's published keys, the issuer, the audience, the expiry, that the token is app-only, and the role; Entra also refuses a token to any app without the role. (ADR 0044, step 7)
- In Azure the poller would be a managed identity with the same role, so even the certificate goes away. (ADR 0044, "Where it would run in Azure")

## If it goes wrong

- Step 5 `AADSTS700027` (assertion signature): the key and the certificate in Entra do not match, or the PEM in `lab.tfvars` was cut. Re-paste the full certificate.
- Step 5 API 403 "app-only token required": the token has no `idtyp` claim. The API registration asks for it in code (`modules/app-to-app`, optional claims); check that the apply ran and get a new token. Do not add it in the portal: Terraform owns the app.
- Step 9 still 200: the token lives 60 to 90 minutes. Wait, then retry.

## Undo

PR: `enable_app_to_app = false`. Stop the server. Delete `~/.contoso-operator/poller.key`, `poller.crt` and any saved token.
