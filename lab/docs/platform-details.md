# Contoso Health Identity Platform: results, limits and evidence

This page has the detail behind the [walkthrough](../../README.md): each result, its evidence, and the known limits.

> **A record of the first run (2026-10-26 to 2026-11-26).** The tenant trials and the Azure subscription stopped on 2026-11-26. Each number on this page has the date of its capture-log row; it shows what ran then, not what runs now. How changes are reviewed today: [assurance](assurance.md). The planned rebuild: [the walk-down](../../demo/walkdown/README.md).

**A Microsoft Entra ID IAM / PAM platform as code. It ran in a real Microsoft Entra tenant, with a capture-log entry behind each result it reports.**
Michael Williams · IAM / PAM Engineer — Entra ID, Conditional Access, PIM, PAM, identity as code · Microsoft SC-300

![Architecture](../../lab/docs/architecture.svg)

Contoso Health is a fictional ~5,000-person hospital group. It is hybrid (on-prem
AD plus Entra ID), regulated (HIPAA, SOX) and has just acquired a clinic that
runs on Okta. Clinicians cannot be locked out of patient care, so every control
here is designed around that constraint. This repository is the identity
platform for that scenario. The clips follow one new employee, Sam Rivera, from
hire to departure. The leaver numbers below come from an earlier run for nurse
Dana Okafor.

The walkthrough clips are in [`demo/`](../../demo/README.md). Steps that changed the lab show screens captured in the tenant before 2026-11-26.

## Results (measured in the tenant)

Each number is from a row in [`lab/evidence/capture-log.csv`](../../lab/evidence/capture-log.csv) (the E-number).

| Outcome | Measured |
|---|---|
| **Leaver off everywhere** | HR record to AD disabled in 7 seconds, Entra in about 2 minutes 47 seconds, AWS in 9 minutes (E52). The KPI script measures the same leaver at 2.7 minutes from HR to Entra (E72) |
| **MFA registration** | 2 of 20 counted users have registered an MFA method (E73). Most synthetic staff never sign in, so they never register. 21 of 21 users in scope are under an enforced MFA policy (E72); a user with no method is asked to register at first sign-in. The counts are raw, from different dates and sets: E72 and E73 counted users on 2026-11-05; the HR feed holds 60 worker rows on 2026-11-06 |
| **Standing admin power** | 2 of 3 human admins hold admin rights only through just-in-time activation; this counts who can only elevate, not who did (E72). Still standing: 1 human admin (the build account, Known limitations), the 2 break-glass accounts (standing by design), and 2 Tier-0 workload identities: APPLY, the pipeline's write identity (ADR 0005), and the lab operator (ADR 0024). ADR 0030 (PR #227) cuts the operator to read-only day to day |
| **Sign-in policies** | 10 of 12 Conditional Access policies enforced (live read 2026-11-16). 9 ran report-only first and were graduated, each in its own PR (E30); CA061, for the clinic app, was enforced at once on 2026-11-08 (E184). All 12 exclude the break-glass group. Report-only ran for about a day, not 14 days, under recorded exception E9 (trial tenant only). Few synthetic users sign in, so the report-only data covers only the accounts that did (E73) |
| **Robot accounts** | 19 non-human identities inventoried against the OWASP NHI Top 10 in the first run, 8 of them with no accountable owner (E70). The second run on the same day found 20 identities and 0 with no accountable owner (E70a) |
| **Blocked combinations** | A nurse asking for controlled-substance dispensing access is refused at request time (E39c), and the after-the-fact report finds 0 people holding both sides (E71) |
| **Change control** | More than 80 merged pull requests and more than 30 pipeline applies by 2026-11-05. The drift check caught a real Microsoft schema change on its first tenant run (2026-11-05), which was reviewed and taken into the baseline (#112, #113) |
| **Detections** | Detections designed as code in `lab/kql` (which count is which: the counts table in [`lab/kql/README.md`](../../lab/kql/README.md)). 15 ran in Sentinel, plus Microsoft's Fusion rule (live read, 2026-11-08 UTC; it was 17 on 2026-11-07, before #220 retired one and the last apply). Recount after each apply. In the 30 days before that read, 11 of them raised alerts on real tenant events, most of them the lab's own build and admin work; the per-rule table is in [`lab/kql/README.md`](../../lab/kql/README.md). On synthetic replays: 277 of 277 cases on the Kusto emulator and 22 of 22 Splunk searches (E60a, E61); the 2 added on 2026-11-06 passed 25 cases on the Log Analytics engine (E114) and are not deployed |
| **Audit evidence** | A SHA-256 evidence pack filed in a versioned store with an immutability policy, where a delete was refused and an overwrite kept the old version (E06, E56). The policy is **Unlocked** in the lab on purpose, so an Owner or CI's Contributor could still shorten or remove it; production locks it and keeps the account outside the identity team's subscription (Known limitations). A delete lock on the account is BUILT, off until applied. GitHub Actions now collects all 7 records under a read-only identity and reads every file back (E74) |

What broke along the way, and the control each failure added: [field notes](../../lab/docs/field-notes.md).

> **Status on 2026-11-05 (kept as a record; the table above has later numbers): running in a real Microsoft Entra tenant.** More than 80 merged pull requests and more than 30 pipeline applies; 9 of 11 sign-in policies enforced (12 and 10 from 2026-11-08); single sign-on and automatic accounts live for AWS, ServiceNow and Okta; tenant evidence from E01 on in [`capture-log.csv`](../../lab/evidence/capture-log.csv). Every tenant feature sits behind a staging flag that defaults to off, and anything only a live tenant can confirm is marked `verify:` in the code.

**Which tests matter.** Raw test counts prove little, because the mocks only test what was expected. The checks that count are the ones seen to fail ([ADR 0026](../../lab/docs/adr/0026-positive-controls-every-check-seen-to-fail.md): each scanner must fail on a bad fixture), and the tests added after a real tenant failure. Examples from the [field notes](../../lab/docs/field-notes.md): two checks that could pass without checking anything (note 9), the leaver script that said FAILED after AWS had already disabled the user (note 3), and the evidence pack that was one record short (note 10).

<details>
<summary>Offline checks and local harnesses (the evidence behind BUILT and RAN · harness)</summary>

What ran on the author's machine (first on 2026-10-20 and 21 UTC, the detection harness again on 2026-10-31):

> - **Offline checks (the evidence for BUILT):** `terraform validate` passes
>   in all 19 Terraform directories, and 356 mocked `terraform test` runs pass
>   across all 19 (333 in the Entra / Azure / AWS / Okta roots and modules, 23 in
>   the three Kubernetes roots). The lab's Pester suite passed 1,000 tests (run 2026-10-26; 917 on 2026-10-21; counts from those runs only: CI runs the current suites on every PR)
>   with every Graph call mocked, and the ITDR suite 284. PSScriptAnalyzer
>   reports 0 errors, `shellcheck -x` reports no findings on all 41 shell
>   scripts, actionlint is clean on all 7 workflows, and Checkov reports 0
>   failed checks (each accepted finding is skipped inline, with its reason,
>   on the resource).
> - **Local harnesses (RAN · harness):** one runner (`lab/pam/test/run-all.sh`,
>   run `20261021T000019Z`) ran eight PAM suites: 610 checks passed, 0
>   failed, 1 skipped. 498 of them ran end to end in Docker: the PAM flow against a Samba AD
>   domain controller (284/284, including Tier-0 dual control and a recorded RDP
>   session to a Linux xrdp stand-in for the domain controller), the midPoint
>   certification campaign (91/91), dynamic database credentials (60/60) and the
>   Vault audit feed for the PAM anomaly detection (63 passed, 1 skipped: no
>   local Splunk). The other 112 are offline unit and fixture tests: dual
>   control against a local ServiceNow mock (45), the session-recording format
>   check (29), the audit ingest script (30) and the dependency-scan matching
>   logic (8; the scan itself has never run on a Windows host). The optional
>   `--scale` suite put 500 synthetic privileged accounts through the same
>   discovery, onboarding, rotation and reconciliation scripts (79/79, GAP
>   0). The Kubernetes segment passed 12/12 pipeline stages and 64/64
>   end-to-end checks on a throwaway kind cluster. The 22 KQL detections of that day ran
>   on the Azure Data Explorer Kusto emulator, a local KQL engine, against
>   synthetic tables and events: 22/22 rules and 277/277 cases passed
>   (`lab/evidence/kusto/20261031T060102Z/`; the earlier 223-case run is
>   `20261021T001217Z`). Sentinel's `_GetWatchlist` is
>   shimmed there. **The emulator is not a Log Analytics workspace and not a
>   tenant**: that run scheduled nothing in Sentinel; the Sentinel rules came later (E15 enabled 11 plus Fusion, E15b added the ITDR set), 17 scheduled by Terraform in all.
> - **Run on synthetic events:** every SPL twin fired on the local Splunk 10.4.4
>   replay of the detection test cases: 22 of 22 saved searches returned rows
>   (E59, E59a, E61). The tenant-backed Log Analytics replay still needs a live
>   admin session.
>
> Hashed run records (a `SHA256SUMS` file each) are in
> [`lab/evidence/`](../../lab/evidence/), with an index of what each one shows,
> how to re-check it and what it does not prove: the midPoint campaign,
> dynamic database credentials, the PAM flow (`pam/`), the DR drill's
> RTO/RPO report (`pam-dr/`), the 500-account run (`pam-scale/`), the
> Kubernetes run (`k8s/`), the KQL detections on the Kusto emulator
> (`kusto/`) and one run of every offline check plus the PAM
> runner's default suites (`offline-tests/20261020T235044Z/`). The counts
> above come from that last record, except the 500-account, Kubernetes and
> Kusto runs, which have their own; the PAM flow's own detail is in `pam/20261020T220031Z/`.
> For the PAM suites other than the flow, the record holds the counts and
> the runner's console output; per-suite logs are not published (they name
> lab accounts), so re-run the suites to check them. The plan for what the
> tenant run captures, and on which day, is
> [`lab/docs/evidence-capture-plan.md`](../../lab/docs/evidence-capture-plan.md).

</details>

---

## Start here

| Read | Why |
|---|---|
| [Target state](../../lab/docs/target-state.md) | Where the platform is going, mapped to Microsoft's Enterprise Access Model, with what exists today against each layer |
| [Architecture decision records](../../lab/docs/adr/README.md) | 38 decisions (0001-0038), each with the options rejected, what it costs and what would change it. Short path: read [0005](../../lab/docs/adr/0005-risk-acceptance-apply-identity-tier0.md) (the apply identity), [0003](../../lab/docs/adr/0003-ca-exclusions-and-break-glass.md) (break-glass), [0020](../../lab/docs/adr/0020-pim-activation-design.md) (PIM), [0024](../../lab/docs/adr/0024-lab-operator-workload-identity.md) (the lab operator) and [0026](../../lab/docs/adr/0026-positive-controls-every-check-seen-to-fail.md) (every check seen to fail) first |
| [Field notes](../../lab/docs/field-notes.md) | What broke while building and running it in the tenant, how I found it, and the control I added |
| [CISO brief](../../lab/docs/ciso-brief.md) | The ask: licensing, the open risk acceptance, named owners |
| [Threat model](../../lab/docs/threat-model.md) | Public identity incidents, step by step, against the control and detection meant to stop each step, and the gap left |
| [Break-glass password rotation](../../lab/docs/runbooks/break-glass-password-rotation.md) | How the owner rotates a seeded break-glass password straight into Keychain (BUILT; a read on 2026-11-07 showed it was never rotated, E11f) |
| [Break-glass drill runbook](../../lab/docs/runbooks/break-glass-drill.md) | How the emergency-access accounts are proven every quarter (the first lab drill ran on 2026-11-05, E49) |

Also: [roadmap](../../lab/docs/roadmap.md), [risk register](../../lab/docs/risk-register.md),
[vendor evaluation](../../lab/docs/vendor-evaluation.md),
[passwordless rollout plan](../../lab/docs/passwordless-rollout-plan.md),
[Okta migration runbook](../../lab/docs/okta-migration-runbook.md),
[standards](../../lab/docs/standards/) (IAM, privileged access, NHI, CA design
principles, app onboarding intake, exceptions, RACI, and the
[operating model](../../lab/docs/standards/iam-operating-model.md): decision
rights, forums, service levels, what is reported to whom) and
[runbooks](../../lab/docs/runbooks/) (break-glass drill, compromised identity, CA
graduation and change review, PIM activation support, JML exceptions,
help-desk identity verification, onboarding an engineer, the
[identity incident tabletop](../../lab/docs/runbooks/identity-incident-tabletop.md)
and its [post-incident report template](../../lab/docs/runbooks/post-incident-report-template.md)).

**Who owns what in the scenario:** HR owns the source of truth for every
workforce identity, IAM owns the platform and its policies, the SOC owns
detection and response, and audit consumes the evidence pack. The RACI is in
[`lab/docs/standards/raci.md`](../../lab/docs/standards/raci.md).

## What it demonstrates

Status words, used the same way everywhere in this repository:

| Status | Meaning |
|---|---|
| **RAN · tenant** | Executed against a real Microsoft tenant, with evidence: an E-row in [`capture-log.csv`](../../lab/evidence/capture-log.csv) |
| **RAN · harness** | Executed end to end in a local harness (Docker, kind), checks passing |
| **BUILT** | Code that passes offline checks (validate, lint, mocked tests), behind a staging flag that is off, never applied |
| **DESIGNED** | Documented (ADR, runbook, plan), not built |

| Capability | Status | What it does | Decisions | Where |
|---|---|---|---|---|
| **Joiner / mover / leaver** | RAN · tenant: HR feed to AD to Entra to AWS; a joiner workflow (E91), a request approved by the manager (E92), a mover and a timed leaver (E52, E23); leaver KPI 2.7 minutes (E72) | HR feed → API-driven inbound provisioning **to on-prem AD** → Cloud Sync → Entra, with a mass-change guard. Birthright access from HR attributes (automatic assignment policies), Lifecycle Workflows (joiner, leaver, opt-in mover), requestable access packages with 180-day expiry. The leaver revokes sessions, removes access and hands over the workload identities the person owned; SaaS accounts are disabled by SCIM on the next provisioning cycle (or on demand). | ADR 0001, 0006 | [`lab/scripts`](../../lab/scripts), [`lab/iga`](../../lab/iga), [`modules/entitlement`](../../lab/terraform/modules/entitlement) |
| **Hybrid AD (DC01)** | RAN · tenant: DC01 created by the pipeline; Cloud Sync carries AD changes to Entra (E52); its Windows security events reach Sentinel (E15b) | Domain controller VM (NSG limited to the operator, auto-shutdown) and its promotion scripts, including the Vault rotation account's delegated rights | ADR 0013 | [`modules/dc-vm`](../../lab/terraform/modules/dc-vm), [`lab/scripts/dc`](../../lab/scripts/dc) |
| **SSO + provisioning** | RAN · tenant: AWS IAM Identity Center SAML + SCIM (E22, E23), ServiceNow SAML (E57) with its instance switch on and a first staff sign-in from My Apps (E80, E83), ServiceNow provisioning: accounts created and switched off from Entra (E81-E83), Okta coexistence (E58; the Okta side is a separate, human-applied root). BUILT: Clinical Portal OIDC, PAM broker sign-in | Apps as Terraform with one group assignment each; the AWS permission set is a separate, human-applied root. Moving existing apps off AD FS or Okta is a per-app runbook (ADR 0009: one app BUILT in `lab/adfs`, not run; the Okta runbook's Phase 1 is BUILT, ADR 0022). | ADR 0022 | [`modules/apps`](../../lab/terraform/modules/apps), [`lab/terraform/aws`](../../lab/terraform/aws), [`lab/terraform/okta`](../../lab/terraform/okta), [`okta-migration-runbook.md`](../../lab/docs/okta-migration-runbook.md) |
| **Conditional Access as code** | RAN · tenant: 12 policies, 10 enforced (E12, E30, E184; live read 2026-11-16); CA002 and CA021 report-only until passkeys exist | Every policy starts report-only and is graduated one per PR, with one recorded exception: CA061 (Okta wave 1) was enforced at once (exception E12). In the tenant on 2026-11-05: 11 policies, 9 enforced; CA061 made it 12 and 10 on 2026-11-08. CA002 and CA021 stayed report-only (they need passkeys). Terraform can create 13: CA001–CA005 baseline, CA006/CA007 risk-based (High only), CA008 phishing-resistant workforce, CA009 security-info registration, CA010 device-code block, CA020 admin sign-in frequency, CA022 PAM broker + admin portals, CA060 shared clinical workstations. Three more are Graph scripts because the provider cannot express them: CA021, the PIM step-up on authentication context `c1`, and CA023, a step-up on context `c2` for protected actions (changing CA policies or named locations), both rendered by Terraform and written by script; and CA011, a Token Protection pilot. Passkey profiles, TAP and SMS/voice retirement are a desired-state script. Break-glass is excluded from every policy, and a test proves it. | ADR 0003, 0014, 0015, 0016 | [`modules/conditional-access`](../../lab/terraform/modules/conditional-access), [`passwordless-rollout-plan.md`](../../lab/docs/passwordless-rollout-plan.md) |
| **Just-in-time admin (PIM)** | RAN · tenant: tier groups and policies (E16, E16a), Global Administrator policy (E16b), authentication context `c1` (E17c); 2 of 3 admins on just-in-time access only (E72) | PIM for Groups in tiers: 8 Tier-0 groups (approval by an approver group, 4 h, eligibility expires in 180 days; a step-up on authentication context `c1` once CA021 is enforced) and 8 Tier-1 groups (8 h, 365 days; Intune and IGA administration also need approval); Global Administrator eligible per named person (2 h); help desk scoped to an administrative unit; PIM for Azure resources; quarterly default-deny reviews of eligible members. Admin work uses separate cloud-only `adm-` accounts with no licence or mailbox, created from a reviewed register. Designed so break-glass is the only standing Global Administrator: the build account keeps its standing role until the last, opt-in post-apply step converts it to eligible. | ADR 0002, 0020 | [`modules/pim`](../../lab/terraform/modules/pim) |
| **IGA** | RAN · tenant: catalog, 4 access packages and the SoD links (E19), quarterly privileged reviews (E53), a blocked request refused (E39c), the SoD report, 0 violations (E71). RAN · harness: midPoint campaign, 91/91 | Risk-tiered certification (birthright clinical access is never removed because a reviewer stayed silent), nine SoD rules (preventive links + a detective report), review KPIs, B2B guests with sponsors and expiry. midPoint, the SailPoint stand-in, runs a certification campaign end to end: reviewer routing, decisions, a deliberate no-response, automated remediation, hashed evidence. | ADR 0008, 0012 | [`lab/iga`](../../lab/iga), [`modules/entitlement`](../../lab/terraform/modules/entitlement), [`lab/pam/midpoint`](../../lab/pam/midpoint) |
| **Non-human identity governance** | RAN · tenant: inventory of 19 identities (E70), app management and consent policies (E21). BUILT: the Entra Agent ID (switched off) | NHI inventory against OWASP's NHI Top 10, shadow-admin path finder, app management and consent policies, a leaver hand-off that never gives a Tier-0 app to a manager, and an Entra Agent ID with a human sponsor (identity only: no permission, nothing calls it yet) | ADR 0018 | [`lab/scripts/powershell`](../../lab/scripts/powershell) |
| **Identity threat detection and response** | RAN · tenant: Sentinel rules enabled (E15; E15b: 15 lab rules plus Fusion). RAN · harness: the 22 KQL rules on the Kusto emulator (277 cases); the Vault audit feed, 63 checks | 22 KQL detections at the time of the harness run (2026-10-31). **Code today:** 6 rules held back in `itdr_exclude_rules` (`lab.tfvars`), including `tier0_logon_without_checkout` (its Vault feed is retired, ADR 0036); with the enabled rule sets Terraform selects 16 lab rules, 15 scheduled and 1 near-real-time. **Live today:** 15 scheduled lab rules plus Fusion, and no near-real-time rule (live read 2026-11-09 01:19Z), so one selected rule is not live yet; recount after the next apply. Fusion is Sentinel's own rule and is not counted in the code numbers, each with an SPL twin shipped as a Splunk app (all 22 fired on the local synthetic replay, E61): 5 core, 11 ITDR (credentials and consent on workload identities, CA tampering, roles and privileged groups changed outside PIM, admin MFA changes, identity risk, and the AD plane: Tier-0 logons PAM cannot account for, privileged AD group changes, Kerberoasting, DCSync) and 6 more (device-code phishing, risky MFA registration, DC logon outside the operator allow-list, PAM vault misuse, SoD pair completed, PIM activation without step-up). The CI identity is recognised by immutable id only. Containment asks a named approver in Teams first. The native AD-attack signatures (Kerberoasting, DCSync, lateral movement, recon) are led by **Microsoft Defender for Identity**, staged behind `enable_defender_for_identity` (ADR 0023; the sensor and licence are human steps): the four `SecurityEvent` rules are its portable twins, and two rules stay custom because they correlate against the Vault check-out feed and the operator allowlist, which MDI cannot see. The detection layers: **Entra ID Protection** (cloud identity risk, live) + **Defender for Identity** (native AD attacks, staged) + **custom detection-as-code on Sentinel with Splunk twins** (portable). The harness drives real Vault audit events into the detection's table shape. All 22 KQL rules ran on a local KQL engine, the Azure Data Explorer Kusto emulator, against synthetic events (22/22 rules, 277/277 cases; [`lab/evidence/kusto`](../../lab/evidence/kusto)); that is not a Log Analytics workspace or a tenant. The numbers in this cell come from different dates and sets; the counts table in [`lab/kql/README.md`](../../lab/kql/README.md) says which is which. | ADR 0017, 0023 | [`lab/kql`](../../lab/kql), [`modules/monitoring`](../../lab/terraform/modules/monitoring), [`lab/monitoring`](../../lab/monitoring), [`lab/splunk`](../../lab/splunk) |
| **PAM** | RAN · tenant (ADR 0036, Microsoft-native): Key Vault for admin secrets, with the Terraform state-leak proof (E132), Azure Bastion session recording (E186), Intune Endpoint Privilege Management elevation (E188). Windows LAPS on the Intune PC: BUILT. **Earlier build, superseded by ADR 0036, kept until the Delinea Secret Server chapter runs** (RAN · harness: Samba AD DC, 284/284; 500-account scale run, 79/79; dynamic database credentials, 60/60), described here for the record: | Vault discovers, onboards (dependency-gated), rotates and reconciles accounts in an AD-compatible directory (a Samba AD DC in the harness; DC01, Windows Server, at tenant time), 500 synthetic ones in the scale run (reconciliation GAP 0); exclusive, ticket-gated check-out for one named person, with two distinct approvers for Tier 0, neither the requester (dual control); Guacamole records SSH sessions (with an SSH CA) and RDP sessions with injected credentials, the RDP target in the harness being a Linux xrdp stand-in for the domain controller; a separate 3-node rehearsal cluster with a timed DR drill (test data, not the credential vault; restoring rotated credentials is not drilled); 1-hour database logins nobody holds standing. Tenant-time pieces are BUILT, not run: a Windows RDP session on DC01, the Windows dependency scan on DC01 and member servers, Entra sign-in to the broker, ServiceNow change validation against a real instance. | ADR 0036 (supersedes 0007, 0019) | [`lab/pam`](../../lab/pam), [`lab/bastion`](../../lab/bastion) |
| **Workload identity on Kubernetes** | RAN · harness: kind cluster, 64/64. AKS mapping: BUILT | A pod gets its database password with no Kubernetes Secret, env var or manifest value; an admission policy binds the identity to one image digest. The Entra Workload ID equivalent is tested offline and never applied. | ADR 0010 | [`lab/k8s`](../../lab/k8s), [`lab/terraform/k8s`](../../lab/terraform/k8s) |
| **Pipeline with no stored credentials** | RAN · tenant: plan as the read-only identity (E01), apply only after an approval in the apply gate (E02, when the repo was private and the gate was a GitHub issue the owner answered). Now the repo is public: the owner approves in the run itself (**Review deployments → Approve and deploy**, the `prod` environment's required reviewer, "Prevent self-review" on), and the gate script runs in check mode (author, merger and plan fingerprint) and opens no issue (`lab/pipelines/README.md`), a wrong subject refused (E03); more than 80 merged PRs and more than 30 pipeline applies | GitHub OIDC with two identities: read-only on PRs, write only after the owner approves the apply. No PR can change the pipeline's own identities; a human applies those (the apply identity is still Tier 0, a recorded risk acceptance). TruffleHog, plan, Checkov (a failed check blocks the merge) and an AI review on PRs (only while Azure OpenAI is set); who approves what: [the approval rule](../pipelines/docs/3-why-a-public-repo.md#the-approval-rule); offline test suites, and a nightly PAM harness run from a fresh clone, with no credential; actions SHA-pinned. | ADR 0004, 0005 | [`.github/workflows`](../../.github/workflows), [`lab/pipelines`](../../lab/pipelines) |
| **Configuration drift detection** | RAN · tenant: baseline from a tenant export, reviewed in #98 (2026-10-29). The first tenant compare ran on 2026-11-05 and caught Microsoft's schema change (#112); PR #113 refreshed the baseline. Nightly since 2026-11-05 | A nightly, read-only reconcile of the tenant against the committed baseline and the declared intent in `lab.tfvars`: Conditional Access, named locations, authentication strengths and methods policy, PIM role policies, consent and app-management policies, cross-tenant defaults, break-glass exclusions. Tier-0 differences are High and fail the run; findings open one `identity-drift` issue; accepted differences carry an owner and an expiry. Never an automatic revert: the way back is a PR. Real-time twins stay in Sentinel (`ca-policy-changed.kql`, `role-assigned-outside-pim.kql`) | ADR 0021 | [`Export-IdentityConfig.ps1`](../../lab/scripts/powershell/Export-IdentityConfig.ps1), [`Compare-IdentityConfig.ps1`](../../lab/scripts/powershell/Compare-IdentityConfig.ps1), [`config-drift.yml`](../../.github/workflows/config-drift.yml), [`lab/config-baseline`](../../lab/config-baseline) |
| **Operating model and executive reporting** | RAN · tenant: the KPI one-pager from real snapshots (E11b, E72). DESIGNED: the model and the tabletop (never operated) | Decision rights per decision, forums and their cadence, intake doors with service levels, and what is reported monthly to the CISO and quarterly to the board. One script turns a KPI snapshot into that page, with direction of travel and every unmeasured KPI stated as such. A twice-yearly tabletop with four scenarios and a blameless post-incident report template close the loop from incident to PR | — | [`iam-operating-model.md`](../../lab/docs/standards/iam-operating-model.md), [`New-KpiOnePager.ps1`](../../lab/scripts/powershell/New-KpiOnePager.ps1), [`identity-incident-tabletop.md`](../../lab/docs/runbooks/identity-incident-tabletop.md), [`post-incident-report-template.md`](../../lab/docs/runbooks/post-incident-report-template.md) |
| **Measurement and audit evidence** | RAN · tenant: KPIs before and after (E11, E11b, E72), Zero Trust Assessment before (E10; the after run needs an interactive admin sign-in), evidence pack in write-once storage (E06, E56). BUILT: ScubaGear (Windows only), the drill scripts | KPIs measured by script before and after (standing admins, phishing-resistant coverage, HR-to-disable minutes, NHI findings), CISA ScubaGear and Microsoft's Zero Trust Assessment before / after, break-glass and CA-restore drill scripts, and one command that exports a SHA-256-manifested evidence pack mapped to HIPAA / SOX controls into WORM storage | — | [`lab/scripts/powershell`](../../lab/scripts/powershell), [`modules/evidence-store`](../../lab/terraform/modules/evidence-store), [`lab/evidence`](../../lab/evidence) |
| **Out of scope, on purpose** | DESIGNED | Global Secure Access, Verified ID and CIEM: why not now, and what would change that | ADR 0011 | [`lab/docs/adr`](../../lab/docs/adr/README.md) |

A RAN · tenant status names the E-rows behind it. Values not measured yet
(completed access-review decisions with removals) stay placeholders such as
`<measured: ...>` until a real run produces them.

## Real products, and the stand-ins

Apart from the stand-ins below, everything is the real Microsoft, AWS and
ServiceNow product, on free or trial licensing (the Okta coexistence,
`lab/terraform/okta/` and `modules/apps/okta.tf`, is applied against an Okta
Integrator Free org, E58). SailPoint, Saviynt and Workday are licensed to organisations and the
author holds no licence, so a named stand-in does the same job and is said to
be one. For privileged access the lab's target is Microsoft-native
([ADR 0036](../../lab/docs/adr/0036-microsoft-native-pam.md)): Azure Key Vault, Azure
Bastion session recording, Windows LAPS, Intune Endpoint Privilege Management
and PIM. CyberArk and Conjur are not part of the lab. The local Vault and
Guacamole harness is the earlier build of the same ideas.

The register of stand-ins (the HR system, midPoint for SailPoint, the PAM
harness, Splunk and the others), with what each one can and cannot show, is
[`lab/docs/STAND-INS.md`](../../lab/docs/STAND-INS.md). It replaced the table
that was here.

## Repository map

```
.github/                 workflows (plan · apply · AI review · offline lab tests · k8s identity · PAM harness) + Dependabot
lab/terraform/           envs/bootstrap (human-applied trust anchor) · envs/dev (CI-applied) · aws/ · okta/ (human-applied) · k8s/ · modules/
lab/config-baseline/     the reviewed tenant-configuration baseline and drift exceptions, changed only by PR (ADR 0021)
lab/scripts/             mock HR + JML lifecycle, post-apply Graph steps (one orchestrator), NHI / shadow-admin /
                         KPI / assessment scripts, drills, DC build, Intune, ITDR containment + vault feed, demo reset
lab/iga/                 access catalog, birthright rules, SoD rules (SOD-01 to SOD-09)
lab/kql/                 29 detections (the source for Sentinel rules, Log Analytics alerts and the SPL twins)
lab/splunk/              second SIEM (run on synthetic events, E59 to E61): compose, replay ingest, 29 SPL detections
lab/monitoring/          Sentinel playbooks (ARM): notify, approval-gated containment; the KQL emulator harness (ran 22/22)
lab/pam/                 Vault · Guacamole · midPoint (Docker, loopback-only), dynamic DB credentials,
                         HA/DR, and the harnesses with one runner (test/run-all.sh)
lab/k8s/                 kind cluster + audit policy, workload manifests, the one pipeline script, e2e tests
lab/pipelines/           how the pipeline is wired and what a human must configure
lab/evidence/            capture-log.csv (every tenant run, E01 onwards), tenant reports (kpis/, nhi/, sod/,
                         assessments/, config-snapshots/), hashed harness records (midPoint, dynamic DB,
                         PAM flow, DR drill, scale run, Kubernetes, Kusto, Splunk, offline tests), their
                         index, and the drill log (first lab drill 2026-11-05, E49)
lab/docs/                architecture, ADRs, field notes, target state, roadmap, risk register, CISO brief,
                         threat model, vendor evaluation, standards, runbooks, evidence capture plan, stand-ins
```

## Run the checks yourself

None of these needs a tenant or a cloud credential.

```bash
# Terraform: validate + mocked tests (HashiCorp Terraform 1.16.5, not tofu)
cd lab/terraform/modules/pim && terraform init -backend=false && terraform test

# PowerShell: PSScriptAnalyzer + every Pester suite, Graph mocked
pwsh lab/scripts/powershell/tests/Invoke-LabTests.ps1

# PAM: every harness from one entry point (Docker; about 6 minutes once the images are pulled; --scale adds the 500-account run)
cd lab/pam && ./test/run-all.sh
```

`.github/workflows/lab-tests.yml` runs the Terraform and PowerShell checks on
every pull request with no credential, and `pam-harness.yml` runs the PAM
runner from a fresh clone on demand and nightly; both run on GitHub's runners
with no credential. Details are
in each folder's README. The Kubernetes segment is optional and
self-contained (nothing in it talks to Azure or Entra):
`bash lab/k8s/ci/pipeline.sh` builds a kind cluster, tests it and deletes it;
design and limits are in [`lab/k8s/README.md`](../../lab/k8s/README.md).

## Build order (the short version)

**Shortest path:** do the six sign-ups in
[`lab/setup/SIGNUP-KIT.md`](../../lab/setup/SIGNUP-KIT.md) (about 20 minutes, every
value pre-chosen), fill in `lab/setup/handback.env`, and run
[`lab/setup/after-signup.sh`](../../lab/setup/after-signup.sh): it does steps 1–2
below and the GitHub configuration in one go (dry run by default, `--yes` to apply).

1. **Bootstrap** (human, local): state storage, then `lab/terraform/envs/bootstrap`
   (OIDC identities, their RBAC, Entra diagnostics), then admin consent.
2. **Pipeline:** `lab/terraform/envs/dev` through PRs. Staging flags in
   [`lab.tfvars`](../../lab/terraform/envs/dev/lab.tfvars) keep the free tier, the
   premium tier, the DC and Sentinel apart, so no trial clock starts early.
3. **Post-apply:** `lab/scripts/powershell/post-apply/Invoke-PostApply.ps1`
   runs the tenant settings Terraform cannot express, in dependency order,
   dry-run by default, with the break-glass check as a gate.
4. **DC01:** [`lab/scripts/dc`](../../lab/scripts/dc). **PAM:** [`lab/pam`](../../lab/pam).

Details: [`lab/terraform/README.md`](../../lab/terraform/README.md),
[`lab/scripts/powershell/README.md`](../../lab/scripts/powershell/README.md) and
[`lab/pipelines/README.md`](../../lab/pipelines/README.md).

## Safety

There are no secrets in this repository. CI authenticates with OIDC (the
Kubernetes job needs no cloud credentials at all). Tenant identifiers live in
GitHub variables. The operator's IP and email are in the pipeline config Key
Vault, read at run time and masked; GitHub holds 0 stored secrets (read
2026-12-05, [`security-settings.json`](../pipelines/ruleset/security-settings.json)).
Generated credentials, Terraform state, harness logs and tenant evidence
exports are gitignored; the hashed run records in `lab/evidence/` hold
synthetic lab accounts only, no secret. All people and organisations are fictional. See
[`SECURITY.md`](../../SECURITY.md).

## License

[MIT](../../LICENSE)

## Known limitations, and the production fix for each

Written down on purpose. A reviewer will find these in ten minutes; better they read them here first. What already broke, and what changed because of it, is in the [field notes](../../lab/docs/field-notes.md).

| Limitation in the lab today | Why it is this way | What production does instead |
|---|---|---|
| **One human reviews every change.** AI changes come from the bot account `contoso-health-lab-bot[bot]`, and only the owner approves an apply. Until 2026-11-06 the assistant also typed some apply approvals for the owner (32 of 61 approval issues say "reviewed by Claude"); that stopped, and the gate now refuses such approvals (PR #228). Nobody else checks the owner's own review. When the owner writes a change himself, his approval is a self-review. His GitHub sign-ins are on the same PC as the bot key and the agents ([the approval rule](../pipelines/docs/3-why-a-public-repo.md#the-approval-rule)). | One person runs the lab. | A second human. The controls are already on (2026-12-05): "Prevent self-review" on `prod`, and a code-owner approval before each merge (PR #274). With a second person as a reviewer, they give a two-person rule. (`APPLY_TWO_PERSON` works only in the old issue gate; the current check mode ignores it.) |
| **Two sign-in policies are report-only** (CA002 phishing-resistant admins, CA021 step-up for Tier-0 activation). | Software passkeys are registered for the three lab admins and both break-glass accounts (E11c, E11d), stored on the operator machine (a Mac until 2026-12-03, now the Windows PC), not on hardware keys. Enforcing the rule before hardware keys exist would tie every admin sign-in to that one machine. | Register two hardware keys per admin, run the passwordless rollout (`07-Passwordless-Rollout.ps1`), then graduate both through their own reviewed change. |
| **The build account still holds a standing Global Administrator role.** | It created the tenant and the pipeline identities; removing it is the last step, not the first. | Make it eligible in PIM like every other admin, keep the two break-glass accounts as the only standing exceptions, and watch all three with the existing detection rules. |
| **Splunk's live feed was a polling bridge on a laptop.** From 2026-11-05 a LaunchAgent on the operator Mac copied new Log Analytics rows to Splunk every 5 minutes (E113). It stopped when the Mac slept. It was not ported to the PC; the PC runs an on-demand ingest instead. The 2 SPL twins added on 2026-11-06 ran once on the local Splunk as ad-hoc searches: they parse and returned 0 rows (E114). They have not passed a full synthetic replay. | No always-on host in the lab budget. | The Microsoft add-on or Event Hub export into Splunk HEC, with a heartbeat alert when the newest event is older than 15 minutes. |
| **The lab operator is a standing Tier-0 workload identity.** It holds Graph write roles and subscription Owner, its certificate key sat in the operator Mac's login Keychain (since 2026-12-03, Windows Credential Manager on the PC), and no Conditional Access applies to it (ADR 0024). Whoever holds that unlocked machine holds the operator. | One person runs the lab, and helpers need to act in the tenant unattended. | ADR 0030 (PR #227): read-only day to day, write rights only in a time-boxed session the owner opens, the key in hardware, and a workload-identity CA policy (needs a Workload ID Premium licence). |
| **Break-glass credentials sit on the operator machine.** The operator created one software passkey per break-glass account, kept in the operator Mac's Keychain (now Credential Manager on the PC) (E11d, a recorded lab deviation; ADR 0003 asks for two hardware keys in separate safes). The seeded break-glass passwords were never rotated (PR #226). | Trial tenant, no hardware keys bought. | Two hardware keys per account in separate safes, the password rotated or removed, and an alert on any method added to a break-glass account (PR #233). |
| **The evidence store's immutability policy is Unlocked.** An Owner can shorten or remove it. | A locked policy cannot be undone, and this is a trial subscription. | Lock the policy, keep the store in a subscription the identity team has no Owner on, and add a delete lock (PR #223). |
| **Logs are kept 30 days.** | Cost. | 90 days interactive, 1-2 years in a low-cost tier, and audit logs exported to immutable storage for 6 years (ADR 0035, PR #236). |
| **Several products are stand-ins** (HR system, SailPoint, Workday; PAM moved to Microsoft products in ADR 0036). | No free trials exist; each stand-in is named with what it replaces (`lab/docs/STAND-INS.md`). | Swap each stand-in for the real product behind the same interface; the code paths and runbooks do not change. |
| **Eight robot accounts have no accountable owner** (E70). | The inventory (`06-NHI-Inventory.ps1`) found them; assigning owners needs the business to name people. | Owners assigned in the access-package model, enforced by the nightly drift check. |

## How this lab was built

- The owner, Michael Williams, designed and directed this lab. He set the requirements, chose the
  design in each ADR, and decided what ran in the tenant.
- He built it with an AI coding assistant (Claude Code). The assistant wrote most of the code and
  the documents, and ran many steps in the tenant as the lab operator, at his direction. The commit
  trailers (`Co-Authored-By: Claude`) show this.
- The owner approved what the assistant did. He did not personally review every line.
- Until 2026-11-06 the assistant also typed some apply approvals on the owner's behalf. That stopped:
  only the owner approves an apply, by hand, from his own GitHub session. The gate refuses an
  approval that mentions an assistant or a delegation (PR #228, merged).
- AI changes come from a separate bot account, `contoso-health-lab-bot[bot]`. From 2026-11-08 the
  agents' Mac used only the bot for GitHub (since 2026-11-16 the bot also works from the Windows PC,
  which is now the only machine, with the owner's own sign-ins on it too); before that, most PRs were authored with the owner's
  own login (ChromeData), and the bot only merged them. The gate (`APPLY_BOT_LOGIN`) refuses a push
  run whose pull request the bot did not both author and merge; a manual (dispatch) run lists every
  PR it carries, with author and merger, and refuses a commit that does not contain the last
  successful apply (an older re-run would undo newer changes). The `prod` environment has
  "Prevent self-review" on.
- Code review: until 2026-11-08 the ruleset required **0** approvals, so scripts that run on DC01,
  the HR connector and the cockpit merged on automated checks and an AI review only. The fix is a
  required code-owner approval by the owner on every PR (`.github/CODEOWNERS`,
  [`lab/pipelines/docs/5-setup-checklist.md`](../pipelines/docs/5-setup-checklist.md) section F). It is live
  since PR #274 (2026-11-10; ruleset export 2026-12-05). The full rule and its limits:
  [the approval rule](../pipelines/docs/3-why-a-public-repo.md#the-approval-rule).

## After the trials end (2026-11-26)

The Microsoft 365 E5, Entra ID Governance and Intune trials end on 2026-11-26 (E08). After that date:

- **Stops working:** PIM activation, access reviews, Lifecycle Workflows, entitlement management,
  risk-based Conditional Access and Intune Endpoint Privilege Management. They need Entra ID P2,
  Governance or Intune licences.
- **Keeps working:** the Terraform code, the offline tests, the pipeline and the capture log. The
  capture-log rows still prove what ran on the date they record. They do not prove it still runs.
- **Detections:** the move to Log Analytics is not automatic. Today `lab.tfvars` has
  `enable_sentinel = true` and `enable_la_alerts = false`. When Sentinel's free period ends, an
  operator must set `enable_sentinel = false` and `enable_la_alerts = true` in one change, then
  apply it through the gate (a precondition in `modules/monitoring/main.tf` refuses both on).
  The same KQL then runs as Log Analytics scheduled query alerts. The alert email goes out only
  when `alert_email` is set. The rules in `sentinel_only_rule_keys` do not carry over: they look
  back 14 days, and a Log Analytics alert looks back at most 2 days. They are
  `security_info_registered_risky`, `sod_violation_granted`,
  `dormant_privileged_account_reactivation` and `keyvault_bulk_secret_read`; output
  `itdr_sentinel_only_rule_keys` lists the ones selected (`modules/monitoring/itdr_v2.tf`,
  `itdr_v3.tf`; verify: the workspace's Sentinel trial end date).
- **What to say:** "This ran in a trial tenant until 2026-11-26. The evidence rows are dated. A
  reviewer who signs in later finds the paid features switched off."
