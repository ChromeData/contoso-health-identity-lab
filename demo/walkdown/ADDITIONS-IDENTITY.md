# Identity additions: chapters 25 to 30

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Six chapters that widen the lab into more of the IAM field. Each one is **built and tested with mocks, not run in a tenant**. Nothing here started a trial, signed in anywhere or changed a tenant. Licence facts were read on Microsoft's, Grafana's and AWS's public pages on **2026-12-05**; read them again on Day -1 (ticket B20).

## Per chapter

| Ch | Runbook | Licence it relies on (page, read 2026-12-05) | Cost | Owner's hours | Must exist first | Fits the 30 days? |
|---|---|---|---|---|---|---|
| 25 | [Identity for AI agents](25-identity-for-ai-agents.md) | Entra Agent ID: "available for all Microsoft Entra customers" (Learn, "What is Microsoft Entra Agent ID?", updated 2026-11-17). Graph activity logs: Entra ID P1 (Learn, "Access Microsoft Graph activity logs", updated 2026-11-25) - E5 trial | $0 | 1.5 live + 0.5 prep | Ch13, ch16 (Sentinel), `enable_identity_additions_detections` (ch31 step 14, or this chapter's PR), sponsor user, two owners | Yes, Day 16 |
| 26 | [A passkey on a phone](26-a-passkey-on-a-phone.md) | Passkeys in Authenticator: Android 14+ / iOS 17+ (Learn, "Enable and support passkeys in Authenticator", updated 2026-12-04). Authentication strengths: Entra ID P1 (Learn, "Authentication strengths overview", updated 2026-06-26) - E5 trial | $0 | 1.5 | Ch7, ch8, the phone (B21) | Yes, Day 17 |
| 27 | [Safe account recovery](27-safe-account-recovery.md) | TAP: no plan named (Learn, "Configure a Temporary Access Pass", updated 2026-12-02); AU-scoped roles P1, PIM P2 - E5 trial. ServiceNow personal developer instance: free | $0 | 1.5 + 0.5 ServiceNow set-up (B23) | Ch9 with `enable_helpdesk_au_scoping`, ch16, the alarm flag (ch25); `nora.diaz` hired on Day 3 with HR phone numbers (B23) | Yes, Day 18 |
| 28 | [Guest and partner access](28-guest-and-partner-access.md) | Cross-tenant trust and targeting: Entra ID P1 (Learn, "Cross-tenant access overview", updated 2026-10-13). Guests: External ID MAU, first 50,000 free (Microsoft Entra pricing page; Learn "External ID Pricing", updated 2026-06-19). Access package, approval, expiry, basic review: P2-era features, not billed for guests (Learn, "ID Governance licensing for guest users", updated 2026-10-06) | $0 (MAU free tier; guest governance add-on NOT linked) | 2 + 0.5 partner prep (B22); 5 min the next day | Ch4, ch13, the alarm flag (ch25); the first lab tenant still signs in | Yes, Days 19-20 |
| 29 | [Access between applications](29-access-between-applications.md) | App registrations, app roles, client credentials: Entra ID Free (Learn, "certificate credentials", updated 2026-06-15) | $0 (API runs on this PC) | 1.5 | Ch21, the alarm flag (ch25); Node 20+, openssl in WSL | Yes, Day 20 |
| 30 | [OpenID Connect: Grafana and AWS](30-openid-connect-grafana-and-aws.md) | Grafana OSS: free (Grafana docs, "Configure Microsoft Entra ID OAuth authentication"). App roles: Entra ID Free; group assignment P1 - E5 trial. AWS IAM: "no additional charge" (AWS IAM FAQs); CloudTrail Event history needs no trail (AWS IAM user guide, CloudTrail integration) | $0 | 2 | Ch21; ch12 (the `aws` root re-linked, RELINK-OKTA-AWS); Docker in WSL; `nora.diaz` (Day 3) and `omar.haddad` (roster) | Yes, Day 21 |

**Total:** about 13 hours over Days 16 to 21. These are the first-run slack days (16 to 19, "re-takes") and the start of the camera days (20 to 22). If the additions go in, move the camera takes to Days 22 to 26; the tear-down stays on Day 27. The Sentinel trial (from Day 2, 31 days) covers the alarms of 25, 27, 28 and 29. Those alarms deploy only with `enable_identity_additions_detections = true`, which chapter 31 step 14 sets on Day 14 (chapter 25's PR sets it if 31 was dropped).

## Not run, and why

| Chapter | Part | Not run: needs |
|---|---|---|
| 25 | Conditional Access for the agent; access package with expiry and sponsor notices for the agent; sponsor tasks in Lifecycle Workflows; custom agent lifecycle policies | Microsoft Agent 365 (or Microsoft 365 E7). Not in the trials; no public Microsoft page documents a free Agent 365 trial for this tenant (the Frontier preview needs one E7 licence). Built instead: an end date in code and a detective alarm |
| 27 | Face Check (selfie match) in the recovery | Pay-per-use Face Check, or Microsoft Entra Suite (a free trial exists, but it would be a third trial clock and needs a Verified ID authority with a domain file). Not used |
| 28 | Sponsors from the user profile, inactive-guest reviews, ML review helpers, "mark as governed", Lifecycle Workflows for guests | The ID Governance for guests add-on (per-guest monthly billing, no free tier). Not used on purpose |

Open `verify:` items that the first run settles (each is in its ADR): the agent blueprint accepts a GitHub-issued federated credential (25); attested Authenticator registration in the admin profile (26); which AuditLogs field holds the PIM justification (27); whether `b2b.tf`'s sponsor approval counts as a billed guest feature (28); that the `idtyp` claim, which the API now asks for in code, arrives in the v2 app-only token (29); Entra redeems Grafana's code with PKCE and no secret on the public-client redirect (30).

## If time runs short: drop in this order

1. **30, the AWS half**, then Grafana. It needs the `aws` root re-linked first (the riskiest dependency), and chapters 23 and 29 already show OpenID Connect.
2. **28.** It needs a second tenant prepared, the review spans two days, and one billing question is open.
3. **27.** The ServiceNow part is a manual install, and REST to `dev467702` failed with 401 before.
4. **29.** Low risk and fully offline-tested; drop it only to save 1.5 hours.
5. **25.** The newest identity topic in the set, but two preview or `verify:` points could stop it on the day.
6. **Never drop 26.** It closes half of the lab's own stated gap: CA002 is enforced; CA021 stays report-only (ADR 0020).

## Offline checks (run in the WSL clone before Day 0)

| Check | Command | Result on 2026-12-05 |
|---|---|---|
| Terraform modules | `terraform init -backend=false && terraform test` in each of `modules/agent-runtime`, `admin-passkey-gate`, `helpdesk-recovery`, `guest-partner-access`, `app-to-app`, `oidc-grafana`, `identity-additions-detections` | 11, 7, 5, 5, 9, 6, 4 passed; 0 failed. Re-run of the changed modules on the merged branch, 2026-12-05: `admin-passkey-gate` 11, `app-to-app` 9, `identity-additions-detections` 6 passed |
| Root `envs/dev` (flags off, `lab.tfvars`) | `terraform test -var-file=lab.tfvars` | 23 passed (the plan is unchanged with the flags off) |
| Root `aws` (with `tests/github_oidc_main_only.tftest.hcl`) | `terraform test` | 40 passed |
| Module READMEs, format | `tools/module-docs.sh --check`, `terraform fmt -check` | current; ok (new files) |
| Agent runtime | `node --test lab/agents/access-review-assistant/tests/agent.test.mjs` | 7 passed |
| ServiceNow recovery check | `node --test lab/servicenow/helpdesk-recovery/tests/recovery.test.mjs` | 17 passed |
| API and caller | `node --test lab/apps/lab-results-api/tests/api.test.mjs` | 18 passed |
| Recovery TAP tool | `Invoke-Pester lab/scripts/powershell/tests/Invoke-RecoveryTap.Tests.ps1` | 16 passed (Pester 6.1.0 on Windows) |
| Alarm rules (KqlLite) | `Invoke-Pester lab/scripts/monitoring/tests/IdentityAdditions.Tests.ps1` | 33 passed |
| Alarm rules (emulator cases) | `python3 -I lab/monitoring/kusto-harness/harness.py check` | OK: 453 cases over 45 rules on the merged branch after the second review, 2026-12-05 (the engine run itself needs `run.sh --accept-eula` by you) |
| AWS proof | `bash lab/oidc/aws/tests/aws-oidc-proof.test.sh` | 7 passed |
| Grafana from these files | `bash lab/oidc/grafana/smoke.sh` (WSL Docker) | PASS: health ok, Entra button, redirect with client id, PKCE S256, localhost redirect |
| Workflows | `actionlint` on `agent-runtime.yml`, `aws-oidc-proof.yml` | no findings |
| ADR status words | `python3 -I .github/scripts/check-adr-status.py` | no contradiction |

Jira: the 5 "Before" tasks (B20 to B24; on the identity branch they were BA1 to BA5) and the 6 chapter tickets are in [`jira-tickets.csv`](jira-tickets.csv). The schedule is in [RUN-PLAN.md](RUN-PLAN.md), which wins where the two differ.
