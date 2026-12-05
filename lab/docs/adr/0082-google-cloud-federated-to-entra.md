# ADR 0082: Google Cloud for the analytics team, federated to Entra (no Google passwords, no keys)

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** BUILT (2026-12-05): the root `lab/terraform/gcp` validates and 7 mocked test runs pass; its lock file is committed (google 8.12.0, azuread 3.10.0). Never applied; no Google Cloud account exists.
- **Date:** 2026-12-05 (amended 2026-12-05 after review 2: see the amendment below)
- **Scope:** Contoso Health lab scenario. Backlog chapter C03.

## Context

The hospital's analytics team works in Google Cloud (BigQuery). The lab already federates AWS (ADR 0025). A third cloud tests whether the identity design is a pattern or a one-off: staff must sign in with their Entra account, roles must come from Entra groups, and the lab's pipeline must act in Google Cloud without a service-account key.

## Options considered

1. **Workforce identity federation (people) + workload identity federation (pipeline).** No Google identities for staff; no keys. Workforce pools need a Google Cloud **organization**.
2. **Cloud Identity / Google Workspace accounts provisioned from Entra (SAML SSO + SCIM).** The classic route: every person gets a Google account, synced. More objects to govern; it needs the same organization.
3. **Service-account keys for the pipeline.** A long-lived JSON key: the secret the lab exists to remove.

## Decision

Option 1. One root, three flags:

- **People (`enable_workforce`):** pool `contoso-health-staff` at the organization, provider `entra-id` (OIDC). The Entra app `app-gcp-workforce-federation` uses the **implicit id_token flow**, so Google stores no Entra client secret. Mapping: `google.subject = assertion.oid`, `google.groups = assertion.groups`. Condition: `assertion.tid == '<tenant>'`. Only the two groups may sign in (`app_role_assignment_required`).
- **Groups, not people, hold roles:** `GCP-Analytics-Readers` gets BigQuery Data Viewer on the dataset and Job User on the project. `PIM-GCP-Analytics-Admins` (PIM for Groups, no standing member, 2 hours) gets Data Owner on the dataset.
- **Pipeline (`enable_pipeline_wif`):** a project-level workload identity pool for GitHub. The provider condition pins the **immutable** `repository_owner_id`, `repository_id` and `refs/heads/main` (Google's page requires a condition and advises ids over names). **Direct resource access** on the one dataset (Data Editor), no service account to impersonate.
- **Data (`enable_analytics`):** dataset `clinical_analytics` with synthetic, de-identified counts; tables expire after 60 days.

## Consequences

**Positive**
- No Google password and no key file exist. Leaving the hospital in Entra ends Google Cloud access at the next sign-in (session 1 hour).
- The same PIM-for-Groups pattern as AWS, Kubernetes and SQL.

**Negative, said plainly**
- **An organization is required for workforce federation.** It comes with Cloud Identity Free (or Workspace) on a verified domain. The lab owns `contosohealthlab.com` (Porkbun), so a TXT record verifies it; that is a wait of minutes to hours for DNS.
- **A billing account (a card) is required** for the Free Tier and for the $300 / 90-day Free Trial, and Google verifies identity and payment before the trial starts. The chapter costs $0 inside the Free Tier, but the card must exist.
- A user in more than 150 groups needs the "extra attributes" setup (Google's page); a user in more than 400 groups cannot sign in.
- Group changes reach Google at the next sign-in, not at once.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| A reader signs in to the console with Entra and queries the dataset | C03 step 7 | fill after running |
| The same reader cannot write to the dataset | C03 step 8 (`bq load` refused) | fill after running |
| The admin is refused before PIM activation and allowed after | C03 step 9 | fill after running |
| The pipeline loads the table with no key; a run from another branch is refused | `lab/pipelines/gcp/gcp-analytics-load.yml`, C03 steps 10-11 | fill after running |
| No service-account key exists in the project | `gcloud iam service-accounts list` + keys list: 0 user-managed keys | fill after running |

## Amendment 2026-12-05: state, the admin's token and the Google super admin (review 2)

- **State.** The `gcp` root had no backend, so `init` made local state on
  one laptop: the way the `okta/` and `aws/` state was lost. It now has
  `backend "azurerm" {}`, with blob `gcp.tfstate` in the same state
  container that RELINK-OKTA-AWS section 1 plans for those two roots
  (settings given at `init`, runbook C03 step 3).
- **The admin's token.** `gcloud auth application-default login` as the
  organization admin leaves a refresh token in `~/.config/gcloud`. The
  undo now revokes it (`gcloud auth application-default revoke`).
- **The Google super admin.** `gcp-admin@` is the organization's super
  admin. Sign-up S1 now turns on 2-Step Verification for it before
  anything else.

## Revisit trigger

- The analytics team needs Google Workspace (mail, Drive): move to option 2 for people.
- Google offers workforce federation without an organization.

## Evidence

- `lab/terraform/gcp/` (root, tests, lock file), `lab/pipelines/gcp/` (workflow template, synthetic CSV)
- Runbook `demo/walkdown/backlog/C03-a-third-cloud-federated.md`

## Sources (read 2026-12-05)

- Google Cloud, "Workforce Identity Federation" (docs.cloud.google.com/iam/docs/workforce-identity-federation): pools are configured at the organization level; principalSet formats for groups and whole pools; 400-group limit.
- Google Cloud, "Configure Workforce Identity Federation with Microsoft Entra ID" (OIDC): redirect URI `https://auth.cloud.google/signin-callback/locations/global/workforcePools/POOL/providers/PROVIDER`; implicit flow needs no client secret (`--web-sso-response-type=id-token`, `only-id-token-claims`); 150 groups without extra attributes.
- Google Cloud, "Workload Identity Federation with deployment pipelines": GitHub issuer, "you must use an attribute condition", direct resource access recommended, ids over names.
- Google Cloud, "Google Cloud Free Program" (free-cloud-features): $300 credit for 90 days; "A Google Cloud billing account is required to access the Google Cloud Free Tier"; a payment method and identity verification before the trial starts.
- Google Cloud product page for workforce identity federation: no charge (search result summary; verify on the pricing page on the day).
- verify: Cloud Identity Free sign-up and domain verification steps on the day (the organization page did not name the edition).
