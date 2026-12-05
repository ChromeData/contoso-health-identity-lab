# ADR 0045: OpenID Connect twice - a person into Grafana, a workload into AWS

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** Accepted (lab). BUILT: `modules/oidc-grafana` (behind `enable_grafana_oidc`, off; `terraform test` 6 of 6); `lab/oidc/grafana` (compose, `grafana.ini`; BUILT, and started on this PC on 2026-12-05 with no tenant: `smoke.sh` started Grafana OSS 13.0.2 from these files with placeholder ids, the configuration was accepted and `/login/azuread` redirected to Entra's authorize endpoint with the client id, PKCE S256 and the localhost redirect - no tenant); the AWS side reuses `lab/terraform/aws` `github-oidc.tf` (BUILT 2026-10-20, never applied) with a main-only subject (`tests/github_oidc_main_only.tftest.hcl`, the root's tests 40 of 40), the proof `lab/oidc/aws/aws-oidc-proof.sh` (stubbed test 7 of 7) and `.github/workflows/aws-oidc-proof.yml`. Not run against Entra or AWS.
- **Date:** 2026-12-05
- **Builds on:** ADR 0004 (GitHub OIDC to Entra), ADR 0025 (AWS through Entra), `lab/terraform/aws` README ("GitHub OIDC -> AWS: built, staged off"), Clinic Lab Results (public client with PKCE)
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.

## Context

The hospital's clinical engineering team watches the imaging and interface servers in Grafana, and its access must follow the Entra role, not a local Grafana account. Its build pipeline also reads from AWS, and the platform team allows no stored cloud key. Both are OpenID Connect. The lab already has: Clinic Lab Results (a person, authorization code with PKCE, public client), the Okta federation (Okta as a relying party of Entra, with a client secret), the pipeline into Entra (GitHub's OIDC token exchanged for an Entra token), and chapter 29 (an application with a certificate). Two things are missing: **claims-based authorization in a product people know** (the token decides what the person can do), and **a workload federating into a second cloud** with no stored key.

Facts (read 2026-12-05):

- Grafana: `client_authentication` can be `none`, `client_secret_post`, `managed_identity` or `workload_identity`; PKCE is on by default; app roles named Viewer, Editor, Admin map to Grafana org roles, the most privileged wins; `role_attribute_strict` denies a login with no role; when a user is in more than 200 groups Entra sends an overage claim and Grafana calls Graph (needs `GroupMember.Read.All`).
- Entra redirect URIs: `http` only for localhost; the port is ignored for localhost; `127.0.0.1` is preferred but the portal cannot add an http 127.0.0.1 URI (the manifest or code can).
- AWS: IAM has no charge (IAM FAQ). CloudTrail records `AssumeRoleWithWebIdentity` with `subjectFromWebIdentityToken`, `provider` and `audience`, and shows recent events in Event history with no trail.

## Options considered

**Product for the person's sign-in:** Grafana OSS (chosen: free, widely used, runs in one container, maps app roles to its own roles). A home-made app was rejected (real platforms only).

**Grafana's credential:** a client secret was rejected (the app management policy blocks new secrets, ADR 0018); a public client with PKCE was chosen, the same shape as Clinic Lab Results. In Azure, Grafana would use `managed_identity`.

**Roles from groups or from app roles:** app roles (chosen). The `roles` claim carries only the roles assigned to this app, so it has no overage. The groups claim is limited to `ApplicationGroup` (only the three groups assigned to the app), so even a person in hundreds of groups never reaches 200 here. If the design used all groups and a person passed 200, the token would carry a link to Graph in place of the list, and Grafana would need a Graph permission to read it.

**Workload federation target:** AWS (chosen): the lab already has an AWS account, Identity Center and a built read-only GitHub OIDC role. HashiCorp Vault was rejected (the lab's old Vault harness is superseded, ADR 0036).

## Decision

| | Grafana (a person) | AWS (a workload) |
|---|---|---|
| Who signs in | A lab user in a browser | The `aws-oidc-proof` workflow on `main` |
| Flow | OpenID Connect authorization code + PKCE, public client | GitHub OIDC token, then `sts:AssumeRoleWithWebIdentity` |
| Token that decides | Entra ID token, `roles` = Viewer / Editor / Admin | GitHub token: `sub` = `repo:OWNER@ID/REPO@ID:ref:refs/heads/main`, `aud` = `sts.amazonaws.com` |
| What it gets | A Grafana org role, changed at the next sign-in when the Entra group changes | A 15-minute session of the read-only role: reads allowed, writes denied |
| Refusals | No role: Entra refuses (assignment required, AADSTS50105) and Grafana refuses (`role_attribute_strict`) | Another branch: AccessDenied. A token for another audience (Entra's): InvalidIdentityToken |
| Evidence | Entra sign-in log; Grafana user list | CloudTrail Event history: `AssumeRoleWithWebIdentity`, `subjectFromWebIdentityToken` |
| Code | `modules/oidc-grafana`, `lab/oidc/grafana` | `lab/terraform/aws` `github-oidc.tf` (`github_oidc_subject_suffixes = ["ref:refs/heads/main"]`), `lab/oidc/aws` |
| Cost | $0 (container on this PC; Entra ID Free for the app; P1 for group assignment, E5 trial) | $0 (IAM and STS have no charge; GitHub Actions free on a public repo) |

## Consequences

- **Grafana in a container on this PC is not production.** In production it runs behind https in Azure with a managed identity and a web redirect.
- **The AWS role is read-only by construction** (explicit Deny on writes). A deploy role would trust a protected GitHub environment and is described, not built, in the `aws` README.
- **The AWS root is human-applied** with a short-lived SSO session (RELINK-OKTA-AWS). The AWS account is on the Paid plan with $0 credit; nothing here bills, but read Bills the next day.
- **verify (first run):** Entra accepts Grafana's code redemption with PKCE and no secret on the public-client redirect (the same mechanism as Clinic Lab Results); the GitHub `sub` for a `workflow_dispatch` on main is `...:ref:refs/heads/main` in the immutable form.

## How it is measured

Fill after running.

| Measure | Source | Target |
|---|---|---|
| Grafana role follows the Entra group | Grafana > Administration > Users | Editor, then Viewer after the group move |
| User with no role | Sign-in attempt | Refused |
| Main run | `aws-oidc-proof.json` | as designed: session, read allowed, write denied, wrong audience refused |
| Branch run | `aws-oidc-proof.json` | as designed: AccessDenied |
| CloudTrail | Event history, AssumeRoleWithWebIdentity | `subjectFromWebIdentityToken` = the main subject |

## Revisit trigger

- Grafana moves off the PC: managed identity and https.
- A pipeline needs to WRITE in AWS: build the environment-scoped deploy role from the `aws` README, behind a GitHub environment reviewer.

## Evidence

- `lab/terraform/modules/oidc-grafana/`, `tests/grafana.tftest.hcl`
- `lab/oidc/grafana/` (`compose.yaml`, `grafana.ini`, `.env.example`, `smoke.sh`)
- `lab/terraform/aws/github-oidc.tf`, `tests/github_oidc_main_only.tftest.hcl`
- `lab/oidc/aws/aws-oidc-proof.sh`, `tests/aws-oidc-proof.test.sh`, `.github/workflows/aws-oidc-proof.yml`
- `demo/walkdown/30-openid-connect-grafana-and-aws.md`

## Sources (read 2026-12-05)

- Grafana, "Configure Microsoft Entra ID OAuth authentication": https://grafana.com/docs/grafana/latest/setup-grafana/configure-access/configure-authentication/azuread/
- Docker Hub, grafana/grafana-oss tags (13.0.2, digest sha256:5dad0df1...): https://hub.docker.com/r/grafana/grafana-oss
- Learn, "Redirect URI (reply URL) best practices and limitations" (updated 2026-06-15): https://learn.microsoft.com/en-us/entra/identity-platform/reply-url
- AWS, "Logging IAM and AWS STS API calls with AWS CloudTrail": https://docs.aws.amazon.com/IAM/latest/UserGuide/cloudtrail-integration.html
- AWS IAM FAQs (no additional charge for IAM): https://aws.amazon.com/iam/faqs/
