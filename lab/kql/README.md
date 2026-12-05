# KQL detections

29 identity detections for Contoso Health (24 until 2026-11-07, plus the fourth set below), one `.kql` file each. These files
are the single source: `lab/terraform/modules/monitoring` deploys them as
Microsoft Sentinel scheduled rules (during the Sentinel trial) or as Log
Analytics scheduled query alerts (after it), and each one has an SPL twin in
[`../splunk/detections/`](../splunk/detections/) with the same window,
threshold and output columns.

### The rule counts, side by side (2026-12-05)

Each count is true for its own date and source. Say the one that answers the
question asked.

| Count | Number | Date and source |
|---|---|---|
| Written: `.kql` files | **45** | this folder, 2026-12-05: the 29 of the first run, each with an SPL twin in `../splunk/detections/` (24 until 2026-11-07), and 16 new ones with no SPL twin ([chapters 25 to 35 and the backlog](#chapters-25-to-35-and-the-backlog-16-written-and-tested-not-deployed)) |
| Of those, written for a source that is gone | 3 | `tier0-logon-without-checkout` and `vault-privileged-access-anomaly` (Vault, retired by ADR 0036); `dc-logon-outside-operator-allowlist` (DC01's public IP, removed by ADR 0013's amendment) |
| Running in Sentinel, first day | 11 + Fusion | 2026-10-27, E15 |
| Running in Sentinel once DC01 rows arrived | 15 + Fusion | 2026-10-28, E15b |
| Running in Sentinel, live read | 17 (16 scheduled, 1 NRT) + Fusion | 2026-11-07, the table below |
| Listed in Sentinel at the end | 15 scheduled + Fusion | 2026-12-01, [`tenant-state.json`](../evidence/detection-proof/20261201T051529Z/tenant-state.json) (scheduled rules only; the read does not name them all) |
| Fired on real tenant events | 11 | the 30 days to 2026-11-07, the table below |
| Never fired | 6 | the same read. Re-checked 2026-12-01: 5 proven on synthetic rows and quiet on real rows; Kerberoasting cannot fire on real rows, fixed in the repo, not deployed |
| Ran in Splunk | 22 of 29 | synthetic events: 22 of 22 fired (E61, 2026-10-31). Live tenant rows: only the failed sign-in twin fired (E113, 2026-11-05) |

**Scope.** Splunk is the optional second SIEM. Its SPL column was frozen at
22; the two rules ported on 2026-11-06 got twins anyway, on request, so every
rule here still has one. Entra Agent ID is
optional scope ([ADR 0018](../docs/adr/0018-nhi-ownership-and-agent-identity-sponsorship.md)):
no rule here watches agent identities.

**Status: BUILT, and RAN · harness on a local KQL engine.** The 22 rules of
that day ran on the Azure Data Explorer Kusto emulator on 2026-10-21 (below).
The two added on 2026-11-06 (third set, below) have not run on the emulator:
their cases ran on the Log Analytics query engine instead (RAN · harness,
on the workspace's engine, E114). In the tenant, the Sentinel analytics
rules list read on 2026-11-07 UTC (table below) showed 16 of the first 22 as enabled
scheduled rules (plus Microsoft's Fusion rule); the five in
`itdr_exclude_rules`, the break-glass rule (being moved to a near-real-time
rule, `main.tf`) and the two third-set rules were not in it. (This paragraph
said until 2026-11-06 that no workspace existed; that was out of date.) The live state is in the table below.

### Running in Sentinel, and what has fired (live read, 2026-11-07 UTC)

Read as the lab operator on 2026-11-07, before 02:35 UTC (the evening of
2026-11-06 in US Eastern time): the workspace's analytics rules list, and
`SecurityAlert` counted by rule name over the 30 days before that read. All
dates in this table are UTC, so the two 2026-11-07 rows fall inside the window. "Fired" means alerts on
real tenant events. Most of them came from the lab's own build and admin work
(true events, benign cause); no rule's alerts have been triaged one by one,
so the false-positive column records only what is known.

| Rule (display name) | Running | Alerts, 30 days | Known false positives / notes |
|---|---|---|---|
| Permission granted to an application | Y | 718 | Lab setup grants; noisy during builds |
| Failed sign-in spike from one IP | Y | 149 | Counts interrupts as failures (karen D1; PR #233). E113 was a staged trigger |
| Directory role assigned outside PIM | Y | 144 | Pipeline and operator role work |
| PIM activation | Y | 138 | Every activation is Medium and opens a ticket (karen B5; PR #233). Real activation: E40b |
| Credential added to an app or service principal | Y | 110 | Lab app and operator certificate work |
| CA policy, named location or auth strength changed outside IaC | Y | 108 | All on 2026-10-28/29, the graduation night (E30) |
| Break-glass account sign-in (NRT) | Y | 48 | 2 sign-ins in the 2026-11-05 drill (E49); late rows added alerts (dedup: PR #230) |
| Authentication method changed by an admin | Y | 42 | Lab passkey and TAP setup (E11c, E11d, E100) |
| Member added to a privileged AD group | Y | 12 | 2026-11-07, AD work on DC01 |
| Tier-0 logon on DC01 without a Vault check-out | Y | 9 | 2026-11-07, AD work on DC01 |
| Security info registered from a risky or unfamiliar context | Y | 7 | Break-glass passkey registration (E41a) |
| Legacy authentication attempts | Y | 0 | |
| Sign-in from a blocked / watched country | Y | 0 | |
| DCSync (replication by a non-DC account) | Y | 0 | |
| Device-code flow sign-in | Y | 0 | |
| Kerberoasting (RC4 service tickets) | Y | 0 | |
| Member added to a privileged group outside PIM | Y | 0 | |
| identity-risk, pim-activation-without-auth-context, sod-violation-granted, vault-privileged-access-anomaly, dc-logon-outside-operator-allowlist | N | - | In `itdr_exclude_rules` or waiting for a dependency |
| dormant-privileged-account-reactivation, keyvault-bulk-secret-read | N | - | Third set, flag off (E114) |

So: 24 written, 17 running (16 scheduled, 1 NRT) plus Fusion, 11 seen firing
on real tenant events. Drill and test rules (`Contoso DRILL`, `Contoso TEST`)
are temporary and not counted.

### The six rules with 0 alerts: new status (2026-12-01 UTC)

The table above is the 2026-11-07 read, and it stays as it was. On
2026-12-01 the six rules with 0 alerts were checked again. Record:
[`../evidence/detection-proof/20261201T051529Z/`](../evidence/detection-proof/20261201T051529Z/README.md).

**State of the pipeline.** The Azure subscription is Disabled. loga-idlab
takes no data since 2026-11-26 (`SubscriptionSuspended`). The six rules
still exist in Sentinel and are enabled, but they get no new rows. Each
deployed query was equal to its file here at that read; the Kerberoasting
fix (same day, below) then changed that one file, so it now differs from
the deployed rule. In the 30 days of retention, the
six rules have 0 alerts. No live test was possible.

| Rule | Fires on its events? | Quiet on benign events? | Status |
|---|---|---|---|
| Kerberoasting (RC4 service tickets) | Synthetic rows: yes (4/4) only when the columns are filled. Rows in the real DC01 shape: **no (0/2)** | Synthetic: yes (6/6). Real rows: 597 AES tickets, 0 rows | **DEFECT.** Real 4769 rows have `ServiceName`, `Status`, `TargetUserName`, `IpAddress` empty; the values are in `EventData` only. The old rule cannot fire on real data. **FIXED in the repo, NOT deployed** (see below) |
| DCSync (replication by a non-DC account) | Synthetic rows: yes (6/6) | Synthetic: yes (6/6). Real rows: 66 replication requests by the DC's own account, 0 rows | Logic proven on synthetic rows; benign case proven on real rows |
| Device-code flow sign-in | Synthetic rows: yes (8/8) | Synthetic: yes (2/2). Real rows: 30,921 sign-ins, none device code, 0 rows | Logic proven on synthetic rows |
| Legacy authentication attempts | Synthetic rows: yes (3/3) | Synthetic: yes (2/2). Real rows: 30,921 sign-ins, no legacy client, 0 rows | Logic proven on synthetic rows |
| Sign-in from a blocked / watched country | Synthetic rows: yes (6/6) | Synthetic: yes (2/2). Real rows: 5,088 sign-ins, 0 rows | Logic proven on synthetic rows |
| Member added to a privileged group outside PIM | Synthetic rows: yes (13/13) | Synthetic: yes (8/8). Real rows: 106 direct adds to ordinary groups and 26 PIM activations into privileged groups, 0 rows | Logic proven on synthetic rows; benign case proven on real rows |

"Synthetic rows" = harness cases on the Log Analytics query engine
(`run-on-workspace.py`, read-only, PASS 66/66). "Real rows" = the deployed
query, read-only, look-back set to 31 days, over the real lab rows still in
the workspace. No rule fired on a live event in the tenant. No incident was
made. vm-dc01 was not started.

**Kerberoasting fix (same day).** `kerberoast-rc4-service-ticket.kql` and
its SPL twin now read each column, and read `EventData` when the column is
empty. The 5 real-shape cases are now permanent harness cases. Tested:

- on synthetic rows in the real DC01 shape: the old rule misses both attack
  cases; the fixed rule passes all 15 Kerberoasting cases;
- on the 597 real tickets still in the workspace: the fixed rule reads all
  of them and gives 0 alerts (all are AES tickets for computer accounts);
- full harness, all 29 rules: before 334 PASS, 1 FAIL, 16 SKIPPED (351);
  after 339 PASS, 1 FAIL, 16 SKIPPED (356). The FAIL and the SKIPPED cases
  are the same in both runs and are limits of the workspace path (the FAIL
  case needs an empty watchlist, and the real one has a row).

The fix is **NOT deployed**: the Azure subscription is disabled, so no apply
can run, and Sentinel still has the old rule. The other four DC01 rules were
checked for the same defect on the real rows: their columns are filled, so
they are not affected. Record:
[`fix-in-repo/`](../evidence/detection-proof/20261201T051529Z/fix-in-repo/README.md).

What has run offline (on 2026-10-20, unless marked otherwise):

- `modules/monitoring`'s mocked `terraform test` (32 runs) checks that every
  rule the module deploys exists here, that entity mappings and custom
  details name columns the query really returns, and that the identity ids
  rules judge by are rendered in as immutable ids, never display names.
- The ITDR Pester suite (`lab/scripts/monitoring/tests/Itdr.Tests.ps1`, 284
  passed, 0 skipped, 2026-10-20 21:28 UTC) checks the eleven ITDR rules
  structurally:
  an SPL twin exists, a MITRE section, balanced brackets, terminated `let`
  statements, no "IaC" decided by display name, and the classifying regexes
  give the expected answer on mocked audit rows. KqlLite (its small offline
  interpreter) also runs each rule's row-level pipeline on those rows. KQL
  semantics need a real engine or a tenant.
- **RAN · harness, 2026-10-21:** the Kusto-emulator harness
  ([`../monitoring/kusto-harness/`](../monitoring/kusto-harness/README.md))
  ran all 22 rules, rendered as `modules/monitoring` deploys them, on the
  Azure Data Explorer Kusto emulator: a local container, with tables typed
  from Learn's column lists, synthetic positive and negative events, and
  Sentinel's `_GetWatchlist` shimmed. Result PASS: 22/22 rules, cases PASS
  223, FAIL 0, ERROR 0, XFAIL 0, XPASS 0. Record:
  [`../evidence/kusto/20261021T001217Z/`](../evidence/kusto/20261021T001217Z/)
  (hashed; `shasum -a 256 -c SHA256SUMS` inside it). This is a real KQL
  engine but **not a Log Analytics workspace, not Sentinel and not a
  tenant**: no rule was scheduled, no incident raised, no real log read.
  Writing its fixtures found three rule bugs, fixed here and in the SPL
  twins, and their cases passed on the engine: `sod-violation-granted`
  missed PIM-for-Groups eligibility (Learn's activity string says "role",
  not "group") and
  removals that name the group only in `oldValue`; `app-credential-added`
  dropped every new federated identity credential (`to typeof(string)` is a
  cast, so objects became null; it now uses `tostring()`).
- `lab/pam/test/e2e-vault-anomaly.sh` (RAN · harness, 63 passed, 1 skipped;
  `lab/pam/` is an earlier local build, superseded by ADR 0036 and kept
  until the Delinea Secret Server chapter runs; no current chapter uses it)
  turns **real** Vault audit events into `VaultCheckout_CL` rows and checks
  the six signal predicates of `vault-privileged-access-anomaly.kql`,
  re-stated in `jq`. The KQL itself does not run there.
- `09-SoD-Report.Tests.ps1` checks that the SoD tripwire in
  `sod-violation-granted.kql` and its SPL twin mirror `lab/iga/sod-rules.json`.

Which tenant captures prove each rule fires, and on which day:
[`../docs/evidence-capture-plan.md`](../docs/evidence-capture-plan.md).

## Inventory

**Severity** is the rule's default in Sentinel. "Per row" means the query
returns a `Severity` column and Sentinel takes the alert's severity from it
(the condition for High is given). **Deployed by** is the `envs/dev` flag that
makes `modules/monitoring` create the rule; every flag is `false` in the
committed `lab.tfvars`, so nothing is deployed until a PR flips it.
**Containment**: whether a High incident from this rule can start the
approval-gated containment playbook (`enable_itdr_containment`).

### Core (5)

| Detection | Catches | Severity | Tables | Runs every / looks back | SPL twin | Deployed by | Containment |
|---|---|---|---|---|---|---|---|
| `pim-activation.kql` | A PIM for Groups / PIM for roles activation completed (T1078). Tier 0 decided by group object id first (the group is logged as type "Other"; the old rule never found it) | From the query: Informational for routine non-Tier-0 work (no ticket, no card), Low when off-hours or from a new IP, Medium for Tier 0, High for Tier 0 off-hours or from a new IP | AuditLogs (+ SigninLogs for the new-IP history) | 5 min / 1 day (alerts on the last hour only) | `pim-activation.spl` | `enable_sentinel` or `enable_la_alerts` | no |
| `break-glass-signin.kql` | Any sign-in attempt by an emergency-access account (T1078), matched by the accounts' immutable object ids (a rename does not blind it) or the bg-admin-NN name; one incident per account per day | High | SigninLogs, AADNonInteractiveUserSignInLogs | 5 min / 1 h | `break-glass-signin.spl` | `enable_sentinel` or `enable_la_alerts` | no |
| `blocked-country-signin.kql` | Sign-in from a blocked or watched country; flags a success from a block-list country (a CA gap) (T1078) | Medium | SigninLogs | 5 min / 1 h | `blocked-country-signin.spl` | `enable_sentinel` or `enable_la_alerts` | no |
| `failed-signin-spike.kql` | 10+ credential failures (MFA interrupts not counted) from one IP inside any 10-minute window, windows every 5 minutes: spray or brute force (T1110). The hospital's egress ranges drop out of the brute-force shape only | Medium | SigninLogs (interactive only; the rule header shows the AADNonInteractiveUserSignInLogs union to add) | 5 min / 1 h | `failed-signin-spike.spl` | `enable_sentinel` or `enable_la_alerts` | no |
| `legacy-auth.kql` | Sign-ins over legacy protocols that cannot do MFA; `StillSucceeding` means CA003 is not holding (T1078) | Low | SigninLogs, AADNonInteractiveUserSignInLogs | 1 h / 1 day | `legacy-auth.spl` | `enable_sentinel` or `enable_la_alerts` | no |

### ITDR (11)

| Detection | Catches | Severity | Tables | Runs every / looks back | SPL twin | Deployed by | Containment |
|---|---|---|---|---|---|---|---|
| `app-credential-added.kql` | New secret, certificate or federated credential on a workload identity (T1098.001) | Medium; per row High on a service principal object or a new federated credential outside the CI apply identity | AuditLogs | 5 min / 1 h | `app-credential-added.spl` | `enable_itdr_detections` | yes |
| `app-consent-granted.kql` | Delegated consent, grant or application permission given to an app (T1528, T1098.003) | Medium; per row High when tenant-wide and high-risk | AuditLogs | 5 min / 1 h | `app-consent-granted.spl` | `enable_itdr_detections` | yes |
| `ca-policy-changed.kql` | CA policy, named location or authentication strength changed outside IaC (T1556.009, T1562.001) | Medium; per row High when the change weakens a control | AuditLogs | 5 min / 1 h | `ca-policy-changed.spl` | `enable_itdr_detections` | yes |
| `role-assigned-outside-pim.kql` | Standing directory role assignment not written by PIM, or an active PIM assignment (T1098.003) | High unless the CI apply identity (by immutable id) made it | AuditLogs | 5 min / 1 h | `role-assigned-outside-pim.spl` | `enable_itdr_detections` | yes |
| `pim-group-member-added-outside-pim.kql` | Direct or permanent membership on a role-holding or PIM-governed group (T1098.003); Break-Glass-Admins always High | High | AuditLogs | 5 min / 1 h | `pim-group-member-added-outside-pim.spl` | `enable_itdr_detections` | yes |
| `auth-method-changed-by-admin.kql` | An admin registered, updated or deleted another user's MFA method, TAP included (T1556.006, T1098.005) | Medium; per row High for every privileged target | AuditLogs | 5 min / 2 days | `auth-method-changed-by-admin.spl` | `enable_itdr_detections` | yes |
| `identity-risk.kql` | Open medium/high ID Protection risk not closed by CA006/CA007 or an admin (T1078.004) | High (per row) | AADUserRiskEvents, AADRiskyUsers, SigninLogs | 5 min / 1 h | `identity-risk.spl` | `enable_itdr_detections` (+ bootstrap `enable_identity_protection_logs`, P2) | yes |
| `tier0-logon-without-checkout.kql` | Tier-0 logon on DC01 that PAM does not account for: no Vault check-out, the RID-500 Administrator, or an unmanaged account with special privileges (T1078.002, T1550) | High (per row) | SecurityEvent, VaultCheckout_CL | 5 min / 3 h | `tier0-logon-without-checkout.spl` | `enable_itdr_detections` | yes |
| `ad-privileged-group-change.kql` | Member added to a Tier-0 AD group (4728/4732/4756; Tier1-Server-Admins = Medium) (T1098.007) | High (per row) | SecurityEvent | 5 min / 1 h | `ad-privileged-group-change.spl` | `enable_itdr_detections` | yes |
| `kerberoast-rc4-service-ticket.kql` | RC4 service tickets for user-account SPNs (4769) (T1558.003) | Medium; per row High for 3+ services per requester or a Tier-0 SPN account | SecurityEvent | 5 min / 1 h | `kerberoast-rc4-service-ticket.spl` | `enable_itdr_detections` | yes |
| `dcsync-replication-request.kql` | Directory replication rights used by a non-DC account (4662) (T1003.006) | High (per row) | SecurityEvent | 5 min / 1 h | `dcsync-replication-request.spl` | `enable_itdr_detections` | yes |

### ITDR, second wave (6)

| Detection | Catches | Severity | Tables | Runs every / looks back | SPL twin | Deployed by | Containment |
|---|---|---|---|---|---|---|---|
| `device-code-signin.kql` | Sign-in with the device code flow, or a token from such a session: device-code phishing (T1528, T1566.002, T1078.004); the detective twin of CA010 | Medium; per row High for a privileged user or a medium/high-risk sign-in, Low when blocked | SigninLogs, AADNonInteractiveUserSignInLogs | 5 min / 1 h | `device-code-signin.spl` | `enable_itdr_detections_v2` | yes |
| `security-info-registered-risky.kql` | A user registered their own MFA method from a risky sign-in, a new country or an unmanaged device (T1098.005, T1556.006) | Medium; per row High for every privileged registration | AuditLogs, sign-in logs | 1 h / 14 days | `security-info-registered-risky.spl` | `enable_itdr_detections_v2` (**Sentinel only**: Log Analytics alerts look back 2 days at most) | yes |
| `dc-logon-outside-operator-allowlist.kql` | RDP on DC01, or a network logon from a public IP, not from an unexpired `operator_ips` entry ([ADR 0013](../docs/adr/0013-tier0-domain-controller-exposure.md)) (T1133, T1021.001) | High; per row Medium for failures only | SecurityEvent, `operator_ips` watchlist | 5 min / 1 h | `dc-logon-outside-operator-allowlist.spl` (enabled; an empty `contoso_operator_ips.csv` lookup = every source alerts) | `enable_itdr_detections_v2` (the watchlist with `enable_dc`) | yes |
| `vault-privileged-access-anomaly.kql` | PAM vault misuse: Tier-0 read outside a ticketed check-out, check-out without a ticket, rotation failure, root-token use, failed-login burst, Tier-0 access denied (T1555, T1078, T1110, T1562) | Medium (per row) | VaultCheckout_CL | 5 min / 6 h | `vault-privileged-access-anomaly.spl` | `enable_itdr_detections_v2` + `vault_feed_v2_columns` | **never** (the account is a Vault identity, not an AD one) |
| `sod-violation-granted.kql` | A grant that completes a pair in `lab/iga/sod-rules.json` (SOD-01 to SOD-09) (T1098) | Medium; per row the rule's own risk, Low under an approved exception | AuditLogs, `sod_holdings` watchlist (from `09-SoD-Report.ps1 -HoldingsSnapshotPath`; the upload is tenant-time) | 1 h / 14 days | `sod-violation-granted.spl` (enabled; an empty `contoso_sod_holdings.csv` = grants inside the 14-day window only) | `enable_itdr_detections_v2` (**Sentinel only**). **Not deployed:** held back in `itdr_exclude_rules`, Sentinel answered 400 "Invalid data model" on create (2026-10-29), cause not found | **never** (disabling a clinician over an SoD conflict is a patient-safety event, [ADR 0012](../docs/adr/0012-access-review-no-response-and-clinical-lockout.md)) |
| `pim-activation-without-auth-context.kql` | A Tier-0 PIM activation that PIM let through on plain MFA because authentication context `c1` was not satisfied or CA021 was not enforced (T1078.004, T1556.009). Preview: activation strings still `verify:` | High (per row) | AuditLogs, sign-in logs | 1 h / 1 day | `pim-activation-without-auth-context.spl` | `enable_itdr_detections_v2` (keep in `itdr_exclude_rules` until verified) | yes |

### ITDR, third set (2): ported 2026-11-06, not deployed

Rewritten from the owner's older Sentinel-Privileged-Access repo. Fixed on
the way: the old dormant rule asked for a 90-day look-back (Sentinel allows
14 days, Learn "Create scheduled analytics rules"), compared the string
`ResultType` with a number, and judged privilege by a UPN watchlist; the old
Key Vault rule spelled its tactic `Credentialaccess` (Sentinel's name is
`CredentialAccess`), keyed callers on UPN only (the lab's Key Vault callers
are mostly managed identities, which have none) and counted HTTP 404s as
reads.

| Detection | Catches | Severity | Tables | Runs every / looks back | SPL twin | Deployed by | Containment |
|---|---|---|---|---|---|---|---|
| `dormant-privileged-account-reactivation.kql` | An admin account (adm-* or tier0-admin-NN naming, or a `PrivilegedUserIds` object id) with no successful sign-in, interactive or not, in the 14-day look-back signs in interactively (T1078.004). bg-admin-NN is left to `break-glass-signin` | High; per row Medium when the account was created inside the look-back | SigninLogs, AADNonInteractiveUserSignInLogs, AuditLogs | 1 h / 14 days | `dormant-privileged-account-reactivation.spl` | `enable_itdr_detections_v3` (**Sentinel only**; off in `lab.tfvars`) | yes |
| `keyvault-bulk-secret-read.kql` | One Key Vault caller, keyed on object id, then app id, then UPN: successful reads above max(20, 5x its own 14-day hourly mean), or 20+ refused reads (T1555.006, T1552.001) | Medium; per row High across 5+ distinct secrets | AzureDiagnostics (Key Vault AuditEvent) | 1 h / 14 days | `keyvault-bulk-secret-read.spl` (no data in Splunk: no feed sends AzureDiagnostics) | `enable_itdr_detections_v3` (**Sentinel only**; off in `lab.tfvars`) | **never** (the caller is usually a managed identity; the playbook acts on Entra users) |

What has run for these two (2026-11-06): both queries, unchanged, read-only
on loga-idlab (they compile against the real tables and returned no rows);
their 25 harness cases on the Log Analytics query engine, PASS 25/25
([`../evidence/kusto/20261106T074249Z-workspace/`](../evidence/kusto/20261106T074249Z-workspace/),
E114); `modules/monitoring`'s mocked `terraform test` (`itdr_v3.tftest.hcl`);
both SPL twins as one-off searches on the local Splunk (they parse; the
dormant twin gave the same five accounts and counts as the KQL on the same
shortened window with the dormancy filter removed). Not run: the Kusto
emulator, a Sentinel rule, an incident.

**Fourth set (2026-11-07, review findings B1, B2, C5, D1; `enable_itdr_detections_v4`, off).** RAN · harness on the Log Analytics query engine only (capture log E131); no Sentinel rule exists for them.

| File | Catches | Severity | Table | Schedule | SPL twin | Deployed by | Containment |
|---|---|---|---|---|---|---|---|
| `operator-signin-outside-allowlist.kql` | The lab operator's service principal (by id) signs in from an IP outside the operator_ips watchlist (T1078.004, T1528) | High on success, Medium failures only | AADServicePrincipalSignInLogs | 15 min / 1 h | yes (no data in Splunk: no feed sends this table) | v4 (**Sentinel only**: watchlist) | never |
| `operator-permissions-changed.kql` | An app role, grant, credential, owner or app setting of the operator changed, by anyone, itself included (T1098) | High; Medium for a pure removal | AuditLogs | 5 min / 1 h | yes | v4 | never |
| `break-glass-auth-method-added.kql` | Security info registered or changed on a break-glass account by anyone, an application included (the way the break-glass passkeys were minted, E11d) (T1098.005, T1556.006) | High; Medium for a failure or deletion | AuditLogs | 5 min / 1 h | yes | v4 | never |
| `hr-leaver-lag.kql` | HR leaver disabled in AD but still enabled in Entra 15 minutes later, or the inbound AD write failed (T1078) | High | AADProvisioningLogs | 15 min / 1 h | yes (no data in Splunk) | v4 | never |
| `failed-signin-spray-by-asn.kql` | Credential failures against 10+ distinct users, 3 or fewer tries each, from one ASN in 1 h (T1110.003) | Medium; High when one of them then signs in | SigninLogs, AADNonInteractiveUserSignInLogs | 15 min / 1 h | yes | v4 | never |

### Chapters 25 to 35 and the backlog (16): written and tested, not deployed

Written on 2026-12-05. Each rule has harness cases that pass `harness.py check` offline; the rules of chapters 25 to 30 also pass KqlLite (`IdentityAdditions.Tests.ps1`). None ran on a Kusto engine, a workspace or Sentinel. None has an SPL twin. **Deployed by** names the off-by-default flag that creates the rule; those flags arrives with the Terraform pull request on Day 0. "None" means no module creates it yet: the rule is written and tested, not deployed.

| File | Chapter | Deployed by |
|---|---|---|
| `agent-graph-call-outside-scope.kql` | 25 | `enable_identity_additions_detections` (and `enable_sentinel`) |
| `helpdesk-method-reset-outside-procedure.kql` | 27 | `enable_identity_additions_detections` |
| `guest-invited-outside-access-package.kql` | 28 | `enable_identity_additions_detections` |
| `api-token-unexpected-client.kql` | 29 | `enable_identity_additions_detections` |
| `pam-vault-emergency-access.kql` | 31 | `enable_pam_vault_emergency_rule` (with `enable_identity_additions_detections`, `enable_itdr_detections` and `vault_feed_v2_columns`; runbook 31 step 14) |
| `admin-signin-noncompliant-device.kql` | 32 | None |
| `firewall-deny-from-workload.kql` | backlog N01 | None |
| `dc-interactive-logon-not-via-bastion.kql` | backlog N06 | None (runbook N06 deploys it by hand for one session; ADR 0065). The core rule `dc-logon-outside-operator-allowlist.kql` now skips the Bastion subnet too (in the repo, not deployed) |
| `cba-trust-changed.kql` | backlog D02 | None |
| `linux-local-account-signin.kql` | backlog D03 | None |
| `app-consent-new-app-by-user.kql` | backlog D07 | None |
| `entra-hard-delete.kql` | backlog D08 | None |
| `identity-kpi-off-target.kql` | backlog C06 | `enable_kpi_alerts` (`modules/identity-kpi-monitoring`) |
| `hr-hire-to-account-slow.kql` | backlog C06 | `enable_kpi_alerts` |
| `cloud-sync-stalled.kql` | backlog C07 | `enable_sync_stall_alert` |
| `keyvault-secret-rotation-missed.kql` | backlog C08 | `enable_secret_rotation` (`modules/secret-rotation`) |

## Before a rule can be deployed

Sentinel validates a rule's query when it creates it, and a rule over a table
that has never received data is rejected (and fails the whole apply). So:

- Turn on `enable_itdr_detections` before `enable_sentinel`: it creates the
  telemetry (`VaultCheckout_CL`, its DCR, AMA on DC01) without starting the
  trial.
- Keep any rule whose table is still empty in `itdr_exclude_rules`. The
  usual candidates: `identity_risk` (needs P2 and the bootstrap risk log
  categories), the four DC01 `SecurityEvent` rules (need the Sentinel
  "Windows Security Events via AMA" connector; verify), `vault_privileged_access_anomaly`
  and `pim_activation_without_auth_context`.
- Turn `vault_feed_v2_columns` on in the same PR that runs
  `lab/scripts/monitoring/ingest-vault-audit.sh --signals all`; otherwise
  every Tier-0 check-out without a ticket column alerts.

The identity lists rules judge by (the CI apply identity, privileged groups,
privileged users) are Terraform variables rendered into the query as object
ids. Empty lists fail closed: nothing counts as the CI identity, and the
detections fall back to naming, which can only raise severity. Splunk reads
the same ids from lookups (`../splunk/README.md`).

## Related

- Response playbooks: [`../monitoring/`](../monitoring/) (notify;
  approval-gated containment, [ADR 0017](../docs/adr/0017-approval-gated-identity-containment.md)).
- Operations and the vault feed: [`../scripts/monitoring/README.md`](../scripts/monitoring/README.md).
- The attacks each rule answers: [`../docs/threat-model.md`](../docs/threat-model.md).
