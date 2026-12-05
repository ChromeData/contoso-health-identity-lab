# C03. A third cloud, federated: Google Cloud for the analytics team

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Backlog · 2 h 30 min (plus the domain wait) · $0 inside the Free Tier · **needs a Google billing account (a card)** and Cloud Identity Free

## Ticket (open it first)

- **Summary:** C03: the analytics team signs in to Google Cloud with Entra; the pipeline loads BigQuery with no key
- **Priority:** Medium
- **Request:** Workforce identity federation for staff (no Google passwords, roles by Entra group, admin by PIM) and workload identity federation for the lab's main-branch pipeline (no key).
- **Done when:** A reader queries `clinical_analytics` after an Entra sign-in and cannot write; the admin is refused before PIM activation; the pipeline loads the table and a run from another branch is refused.

## Must already exist

Day 1 (`enable_premium`). The domain `contosohealthlab.com` at its registrar (you can add a TXT record). `gcloud` in WSL. The repository's numeric owner and repository ids: `gh api repos/ChromeData/contoso-health-identity-lab --jq '.owner.id, .id'`.

**Sign-ups, waits and the card, in order (you do these, in your browser):**

| # | Sign-up | Card? | Wait |
|---|---|---|---|
| S1 | Cloud Identity Free at the Google sign-up page, with `contosohealthlab.com`; first admin `gcp-admin@contosohealthlab.com`. Then, before anything else: Google Admin console > Security > 2-Step Verification on for `gcp-admin@` (it is the organization's super admin), and enrol a passkey or security key for it | No | DNS: a TXT record at the registrar, then "Verify". Minutes to hours. |
| S2 | Google Cloud console as that admin: accept the terms. The organization `contosohealthlab.com` is created. | No | Minutes |
| S3 | Billing account (Free Trial: $300 for 90 days, or Free Tier only) | **Yes.** Google verifies identity and the payment method before the trial starts; an authorization hold "released within a few days to a month". | Verification: minutes, can be longer |
| S4 | Project `contoso-health-analytics`, linked to the billing account; enable the IAM, STS, IAM Credentials and BigQuery APIs | No | Minutes |

## Steps

1. [PC] S1 to S4 above. → `gcloud organizations list` shows the id; `gcloud projects describe contoso-health-analytics` works. **LIVE**
2. [PC, WSL] Once, as you: `gcloud auth application-default login` (the first apply only; nothing is saved in the repo). **LIVE**
3. [PC, WSL] In `lab/terraform/gcp`, a `terraform.tfvars` (gitignored) with `organization_id`, `github_owner_id`, `github_repository_id`, `group_owner_object_ids`, `reader_member_object_ids`, `eligible_admin_object_ids`; flags `enable_workforce`, `enable_pipeline_wif`, `enable_analytics` = true. As the operator: `lab/scripts/operator/op terraform -chdir=lab/terraform/gcp init -backend-config="resource_group_name=rg-identity-lab-tfstate" -backend-config="storage_account_name=<state account>" -backend-config="container_name=tfstate-clinic" -backend-config="key=gcp.tfstate" -backend-config="use_azuread_auth=true"` (the state container of [RELINK-OKTA-AWS](../RELINK-OKTA-AWS.md) section 1; the root has `backend "azurerm" {}`, so the state never stays on one laptop), then `plan`, `apply`. → 2 groups, 1 Entra app, the workforce pool and provider, the GitHub pool and provider, 1 dataset, 5 grants. **LIVE**
4. [PC] Google Cloud console > IAM & Admin > Workforce identity federation > `contoso-health-staff` > Providers > `entra-id`. → Issuer `https://login.microsoftonline.com/<tenant>/v2.0`, response type ID token, condition on `tid`. **LIVE**
5. [PC] Google Cloud console > IAM & Admin > Workload identity federation > `github-contoso-lab` > `github-oidc`. → Condition on the numeric ids and `refs/heads/main`. **LIVE**
6. [PC] As the analyst, in a private window: the Google Cloud console federated sign-in (check on the day: the "Sign in with federated identity" link on the console sign-in page) > `locations/global/workforcePools/contoso-health-staff/providers/entra-id`. → The Entra sign-in page, then the console. **LIVE**
7. [PC] BigQuery > `clinical_analytics.daily_census` > Query. → Rows. **LIVE**
8. [PC] Same user: `bq load` or Table > Delete. → Permission denied. **LIVE**
9. [PC] As `adm-`: open the dataset's sharing panel. → No owner rights. PIM > Activate `PIM-GCP-Analytics-Admins`, sign out of Google, sign in again. → Owner rights. **LIVE**
10. [PC] Copy `lab/pipelines/gcp/gcp-analytics-load.yml` to `.github/workflows/`; set repository variables `GCP_WIF_PROVIDER` (output `pipeline_provider`) and `GCP_PROJECT_ID`. PR, merge, then Actions > gcp-analytics-load > Run workflow on `main`. → The load and the query print the totals. **LIVE**
11. [PC] Run the same workflow on another branch (`workflow_dispatch` from a branch). → The job skips (`if`), and a manual `google-github-actions/auth` from that branch is refused by the condition. **LIVE**

## Say this (in your own words)

- Staff have no Google password: Google trusts Entra's signed token for one tenant, and roles go to Entra groups. (ADR 0082)
- The pipeline has no key file: Google trusts GitHub's token only for this repository's id on main. (ADR 0082, Google "Workload Identity Federation with deployment pipelines")
- Workforce federation needs a Google organization, so the first step was a verified domain in Cloud Identity Free. (ADR 0082)

## How long, what it costs

2 h 30 min, plus the DNS wait of S1 (do S1 to S4 the day before). Google Cloud: workforce and workload identity federation have no charge (verify: Google's product page). BigQuery Free Tier covers 10 GB of storage and 1 TB of queries a month (verify on the BigQuery pricing page on the day); this chapter uses kilobytes. A billing account with a card is required even at $0. Entra: app registration and groups are free; PIM needs P2 (E5 trial).

## If it goes wrong

- "Invalid redirect" after the Entra sign-in: the app's redirect URI must match the pool and provider ids exactly.
- Signed in but no access: the token has no groups claim (`group_membership_claims`), or the user is in more than 150 groups.
- `google-github-actions/auth` fails "unauthorized_client": the numeric ids in `terraform.tfvars` are wrong, or the run is not on `main`.

## Undo and stop all billing

`terraform -chdir=lab/terraform/gcp destroy` (as the operator). `gcloud auth application-default revoke` (the organization admin's refresh token from step 2 leaves the PC). Delete `lab/terraform/gcp/terraform.tfvars` if you will not run the chapter again. Google Cloud console > Billing > Account management: close the billing account, or shut down the project (IAM & Admin > Settings > Shut down). Workforce pools are soft-deleted for 30 days (verify on the day). Remove the TXT record only if you also delete the Cloud Identity account.
