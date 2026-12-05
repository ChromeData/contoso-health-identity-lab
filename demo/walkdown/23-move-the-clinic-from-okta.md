# 23. Move the clinic from Okta

Day 13 · 2 h 30 min · cost: $0 (Okta Integrator Free)

## Ticket (open it first)

- **Summary:** Ch23: re-point the clinic's Okta org to the new tenant; cut over Clinic Lab Results
- **Priority:** Medium
- **Request:** The acquired clinic's Okta org `integrator-8288815` still trusts the OLD tenant. Point it at the new tenant, then move the first app (Clinic Lab Results) to Entra with a timed rollback.
- **Done when:** A clinic user signs in to Okta through the new tenant, and the tracker shows Clinic Lab Results cut over with a PASS.

## Must already exist

Chapter 3 (`enable_sso_apps`). The Okta API token: in Credential Manager (`contoso-lab-okta-token`); the scripts read it through the Keychain port. The re-link plan: [RELINK-OKTA-AWS](RELINK-OKTA-AWS.md).

## Steps

0. [PC] Jira: open ticket `I23`. Fill the 12 intake fields for Clinic Lab Results in the ticket ([`app-onboarding-intake.md`](../../lab/docs/standards/app-onboarding-intake.md)). Copy the answers from its [integration record](../../lab/docs/integrations.md#7-clinic-lab-results-oidc-moved-from-okta-wave-1). → Every field has an answer or an exception. **LIVE**
1. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-23-okta`: `enable_okta_federation = true`, `enable_clinic_results_app = true`. → The `okta-clinic-idp` app and CA061 (enforced from the start). **LIVE**
2. [PC, WSL] The Okta root's state is lost: re-link it first ([RELINK-OKTA-AWS](RELINK-OKTA-AWS.md), section 2: read the ids, import, `entra_tenant_id` = the new tenant). Then `terraform -chdir=lab/terraform/okta plan`, then apply, with the new client secret in `TF_VAR_entra_client_secret`. → The plan changes the identity provider "Microsoft Entra ID (Contoso Health)" to the new tenant. **LIVE**
3. [PC] Okta Admin > Security > Identity Providers. → The provider is Active, issuer = the new tenant. **LIVE**
4. [PC] [`lab/okta-migration/README.md`](../../lab/okta-migration/README.md), "How to run it": inventory, then `cutover.mjs` prestage, staging test, cutover, rollback, cutover. → Each step PASS, with its time. **LIVE**
5. [PC] Open `lab/okta-migration/tracker.md`. → Clinic Lab Results: cut over, PASS entra. **LIVE**
6. [PC] Jira: open ticket `U23`. Run [`uat/clinic-lab-results.md`](../../lab/docs/uat/clinic-lab-results.md) as the app owner role, with no admin rights. Record PASS or FAIL per case in the ticket. Close ticket `23` only when every mandatory case is PASS. **LIVE**

## OpenID Connect, two ways (about 3 min)

Ticket `O23`. Show the same OIDC settings twice: by hand on a throwaway app, then as the lab's code for Clinic Lab Results. The clicks never touch the real app.

**By hand (about 2 min).** Demo-only choice: the redirect URI `https://jwt.ms` (Microsoft's token viewer) and the implicit "ID tokens" setting. They let the browser show the ID token. They are not for production: the real app uses the authorization code with PKCE and no implicit grant.

1. [PC] Entra admin center > **Entra ID** > **App registrations** > **New registration**.
2. [PC] **Name** `zz-demo-oidc-<date>`. **Supported account types**: **Single tenant only**. Select **Register**.
3. [PC] **Authentication** > **Redirect URI configuration** > **Add Redirect URI** > **Web** > `https://jwt.ms` > **Configure**.
4. [PC] **Overview**: show the **Application (client) ID** and the **Directory (tenant) ID**. Select **Endpoints**: show the **OpenID Connect metadata document** URL. (Check on the day: the Endpoints button and its label.)
5. [PC] **Certificates & secrets**: show the tabs **Certificates**, **Client secrets** and **Federated credentials**. Add nothing.
6. [PC] **Authentication**: turn on **ID tokens** for implicit and hybrid flows. Save. (Demo only. Check on the day: the tab and the label.)
7. [PC] **API permissions** > **Add a permission** > **Microsoft Graph** > **Delegated permissions** > `openid`, `profile`, `email` > **Add permissions**. Select **Grant admin consent for** the tenant.
8. [PC] **Entra ID** > **Enterprise apps** > **All applications** > the app > **Properties** > **Assignment required?** = **Yes** > **Save**. (Check on the day: the label.)
9. [PC] **Users and groups** > **Add user/group** > one test group > **Select** > **Assign**.
10. [PC] Private window: open `https://login.microsoftonline.com/<tenant-id>/oauth2/v2.0/authorize?client_id=<client-id>&response_type=id_token&redirect_uri=https%3A%2F%2Fjwt.ms&scope=openid%20profile%20email&response_mode=fragment&nonce=demo1`. Sign in as a member of the group. → jwt.ms shows `iss`, `aud` (= the client ID), `oid`, `preferred_username`, `name` and `nonce`. **LIVE**
11. [PC] Do step 10 again as a user outside the group. → Entra refuses: AADSTS50105. **LIVE**
12. [PC] **App registrations** > the app > **Delete**. Then check **Enterprise apps**: the app is gone. (Check on the day.)

Pages checked 2026-12-05 on Microsoft Learn: "How to Register an App in Microsoft Entra ID", "How to add a redirect URI to your application", "Add and manage app credentials in Microsoft Entra ID", "Web API app registration and API permissions", "Manage access to apps", "Manage users and groups assignment to an application", "Microsoft identity platform and OAuth 2.0 authorization code flow".

**As code (about 1 min).** The same settings for the real app, in [`clinic_results.tf`](../../lab/terraform/modules/apps/clinic_results.tf):

| Portal step | Terraform resource | Lines |
|---|---|---|
| 2 Name, single tenant | `azuread_application.clinic_results` (`display_name`, `sign_in_audience = "AzureADMyOrg"`) | 96-100 |
| 3 Redirect URI and platform | `public_client { redirect_uris }`: platform Mobile and desktop, `http://localhost:8471/callback` | 112-114 |
| 5 Credential | None: a public client with PKCE has no secret and no certificate. No password flows: `fallback_public_client_enabled = false` | 118 |
| 7 Delegated `openid`, `profile`, `email` | `local.clinic_results_delegated_scopes` + `required_resource_access` | 73-78, 120-130 |
| 7 Admin consent | Not Terraform: `cutover.mjs prestage` grants it after the apply | - |
| 8 Assignment required | `azuread_service_principal.clinic_results` (`app_role_assignment_required = true`) | 143-157 |
| 9 One group | `azuread_group.clinic_results_users` + `azuread_app_role_assignment.clinic_results_users` | 82-94, 160-166 |

1. [PC] Open the pull request from step 1 (`kan-23-okta`). Show the plan comment: the `Plan:` line and the `clinic_results` resources it adds. **RECORD if the PR is merged:** the plan comment on GitHub.
2. [PC] Show the approval and the apply run (P8 to P11 in [19](19-change-access-with-code.md)). **RECORD**

**Say this (in your own words)**

- A click leaves no review and no record of why. As code, the change is a pull request with a plan, an approval and a history. (target-state, principle 3)
- Clinic Lab Results holds no secret: it is a public client with PKCE. Microsoft says public clients must not use secrets or certificates. (Learn, "Microsoft identity platform and OAuth 2.0 authorization code flow"; `clinic_results.tf`)

## Say this (in your own words)

- Okta trusts Entra as its OIDC identity provider, and the Okta fallback stays. The client secret is never in the pipeline's state or in the repo. It is in Okta, and in the Okta root's own state, in a container only I can read. (ADR 0022, `lab/terraform/okta/README.md`)
- What moved, and what did not. Moved: one app, Clinic Lab Results, now trusts Entra. Not moved: Clinic Billing (no billing service provider in the lab), Clinic Scheduling (a bookmark: the vendor has no SSO), the clinic users, their MFA, and the Okta app itself: it is still active, assigned and hidden. (tracker, E184)
- "Rollback" means: `cutover.mjs` points the app config back at Okta and shows the Okta tile again, with a targeted apply of the Okta root. (E184)
- The Entra side has one 180-day client secret, under an exception policy for that one app; the tenant default blocks secrets. (E58)
- The first cut-over took 30 seconds end to end, the rollback 34 seconds, and the cut-over back 26 seconds. (E184)
- Conditional Access cannot target a public client. The app was split into a client and an API, and CA061 targets the API. (`clinic_results.tf` header, run 42512070374)

## If it goes wrong

- Clinic users get an error at Okta: the provider still points at the old tenant. Repeat step 2.
- A sign-in right after CA061 appears shows no CA061 entry: in the first run that happened once, about 1 minute after the policy appeared (likely propagation). Test again. (E184)

## Undo

`cutover.mjs` rollback (34 seconds in the first run). Tear-down: set the Okta identity provider to Inactive.
