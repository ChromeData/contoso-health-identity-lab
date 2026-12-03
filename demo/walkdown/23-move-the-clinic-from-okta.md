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

1. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-23-okta`: `enable_okta_federation = true`, `enable_clinic_results_app = true`. → The `okta-clinic-idp` app and CA061 (enforced from the start). **LIVE**
2. [PC, WSL] The Okta root's state is lost: re-link it first ([RELINK-OKTA-AWS](RELINK-OKTA-AWS.md), section 2: read the ids, import, `entra_tenant_id` = the new tenant). Then `terraform -chdir=lab/terraform/okta plan`, then apply, with the new client secret in `TF_VAR_entra_client_secret`. → The plan changes the identity provider "Microsoft Entra ID (Contoso Health)" to the new tenant. **LIVE**
3. [PC] Okta Admin > Security > Identity Providers. → The provider is Active, issuer = the new tenant. **LIVE**
4. [PC] [`lab/okta-migration/README.md`](../../lab/okta-migration/README.md), "How to run it": inventory, then `cutover.mjs` prestage, staging test, cutover, rollback, cutover. → Each step PASS, with its time. **LIVE**
5. [PC] Open `lab/okta-migration/tracker.md`. → Clinic Lab Results: cut over, PASS entra. **LIVE**

## Say this (in your own words)

- Okta trusts Entra as its OIDC identity provider, the Okta fallback stays, and the client secret is never in Terraform state. (ADR 0022)
- The Entra side has one 180-day client secret, under an exception policy for that one app; the tenant default blocks secrets. (E58)
- The first cut-over took 30 seconds end to end, the rollback 34 seconds, and the cut-over back 26 seconds. (E184)

## If it goes wrong

- Clinic users get an error at Okta: the provider still points at the old tenant. Repeat step 2.
- A sign-in right after CA061 appears shows no CA061 entry: in the first run that happened once, about 1 minute after the policy appeared (likely propagation). Test again. (E184)

## Undo

`cutover.mjs` rollback (34 seconds in the first run). Tear-down: set the Okta identity provider to Inactive.
