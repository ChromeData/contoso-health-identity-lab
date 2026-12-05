# 30. OpenID Connect: a person into Grafana, a workload into AWS

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Day 21 · 2 h · cost: $0 (Grafana OSS in a local container; Entra app roles: Entra ID Free, group assignment: Entra ID P1 in the E5 trial; AWS IAM and STS: no charge; GitHub Actions: free on a public repository)

Status: built and tested with mocks; the Grafana container was started from these files with no tenant. Not run against Entra or AWS ([ADR 0045](../../lab/docs/adr/0045-openid-connect-grafana-and-aws.md)).

## Ticket (open it first)

- **Summary:** Ch30: Grafana roles from the Entra token; the pipeline into AWS with no key
- **Priority:** Medium
- **Request:** Sign in to Grafana with Entra and show the role change with a group move; run the AWS proof from main and from a branch.
- **Done when:** A user moves from Editor to Viewer by a group change; a user with no role is refused; the main run is "as designed"; the branch run is refused; CloudTrail shows the session's subject.

## Must already exist

Chapter 21 (the PR flow), chapter 12 (the `aws` root re-linked, RELINK-OKTA-AWS). Docker in WSL. Test users `nora.diaz` (hired on Day 3, RUN-PLAN; her passkey from chapter 27) and `omar.haddad` (roster, no Grafana group; a one-time pass for his first sign-in, issued like Sam's in chapter 1 step 6, by chapter 27's procedure: a TAP issued in the portal raises chapter 27's alarm).

## Steps

1. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-30-grafana`: `enable_grafana_oidc = true`, two owners. → The plan: 1 app with 3 roles, 3 groups, 3 role assignments, 0 credentials. **LIVE**
2. [PC] Entra > Groups > `App-Grafana-Editors` > add `nora.diaz`. → Member. **LIVE**
3. [PC, WSL] `lab/oidc/grafana`: `.env` from `terraform output grafana_settings`, then `docker compose up -d`. → `curl -s http://localhost:26000/api/health` shows `"database": "ok"`. **LIVE**
4. [Private window] http://localhost:26000 > Sign in with Microsoft Entra ID > `nora.diaz`. → Grafana shows her as Editor (profile > Organizations). **LIVE**
5. [PC] Move `nora.diaz` from `App-Grafana-Editors` to `App-Grafana-Viewers`. Sign her out and in again. → Viewer: the "New dashboard" button is gone. **LIVE**
6. [Private window] Sign in as `omar.haddad` (no group). → Refused by Entra: AADSTS50105, not assigned. **LIVE**
7. [PC, WSL] `lab/terraform/aws` with the SSO session: `enable_github_oidc = true`, `github_oidc_subject_suffixes = ["ref:refs/heads/main"]`, apply. Set the repository variable `AWS_READONLY_ROLE_ARN` from `terraform output -raw github_readonly_role_arn`. → One OIDC provider, one role. **LIVE**
8. [PC] GitHub > Actions > aws-oidc-proof > Run workflow from `main`. → The log: role session, read allowed, write DENIED, token for Entra REFUSED, `RESULT: as designed`. **LIVE**
9. [PC] The same workflow from branch `kan-30-grafana`. → `REFUSED as designed (AccessDenied: the trust names main only)`. **LIVE**
10. [PC] AWS console > CloudTrail > Event history > Event name `AssumeRoleWithWebIdentity`. → The main run's event: `subjectFromWebIdentityToken` = `repo:...:ref:refs/heads/main`, role session `gh-run-<run id>`; the branch run's refusal. **LIVE**

### OpenID Connect in this lab, in one minute

| Integration | Who signs in | Flow | Token that decides | Credential the client holds |
|---|---|---|---|---|
| Clinic Lab Results (ch23) | A person | Authorization code + PKCE | Access token for its API, scope `Results.Read` | None (public client) |
| Okta federation (ch23) | A clinic person, at Okta | Authorization code; Okta is the relying party of Entra | Entra ID token, read by Okta | A client secret (ADR 0022) |
| Pipeline into Entra (ch19, 21) | A GitHub workflow | Client credentials with a GitHub OIDC token as the assertion (workload identity federation) | Entra access token for Graph / Azure | None (federated credential) |
| AI agent (ch25) | An agent in a GitHub job | Two steps: GitHub token, then T1 as the blueprint, then the agent's token | Entra access token, subject = the agent identity | None (federated credential) |
| Application to application (ch29) | An application | Client credentials with a certificate assertion | Entra access token, `roles = [LabResults.Read.All]` | A certificate (30 days) |
| Grafana (ch30) | A person | Authorization code + PKCE | Entra ID token, `roles = [Editor]` | None (public client) |
| Pipeline into AWS (ch30) | A GitHub workflow | GitHub OIDC token to `sts:AssumeRoleWithWebIdentity` | GitHub token: `sub` = main, `aud = sts.amazonaws.com` | None |

## Say this (in your own words)

- In Grafana the token decides: Entra puts the app role in the ID token, Grafana makes the person that role, and a group change in Entra changes what they can do at the next sign-in. (ADR 0045; Grafana docs, read 2026-12-05)
- I use app roles, not group lists, so a person in hundreds of groups never triggers the group overage, where Entra sends a link to Graph in place of the list. (ADR 0045)
- The pipeline signs in to AWS with GitHub's token: AWS trusts only this repository's main branch and the STS audience, so a branch or a token minted for Entra is refused, and no AWS key exists. (ADR 0045; CloudTrail `AssumeRoleWithWebIdentity`)

## If it goes wrong

- Step 4 AADSTS50011 (redirect mismatch): the `root_url` in `grafana.ini` and the Entra redirect must both be `http://localhost:26000/login/azuread`.
- Step 4 "invalid_client" at the token step: the public-client redemption is the open `verify:` in ADR 0045; check that the redirect is under "Mobile and desktop", not "Web".
- Step 4 Grafana "login failed: no role": the user is not in a role group, or `role_attribute_strict` found no role claim.
- Step 8 AccessDenied on main: compare the run's OIDC `sub` with `terraform output github_readonly_role_subjects`.

## Undo

`docker compose down -v`. PRs: `enable_grafana_oidc = false`. `aws` root: `enable_github_oidc = false`, apply. Delete the repository variable.
