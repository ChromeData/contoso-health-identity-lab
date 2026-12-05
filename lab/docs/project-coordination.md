# Project coordination: the application migrations

**Verdict.** Four apps move to Entra: three from the clinic's Okta org and one from AD FS. One has moved (Clinic Lab Results, E184). This page holds the cut-over plan and rollback point per app, the project RAID items, who is told what and when, and a weekly status template. The roles are the scenario's; one person plays them all ([`STAND-INS.md`](STAND-INS.md)). Who is responsible and accountable is in [`standards/raci.md`](standards/raci.md).

Related: [BRD](brd.md) Set D · [UAT](uat/README.md) · [delivery](delivery.md) · [Okta migration runbook](okta-migration-runbook.md) · [`lab/adfs`](../adfs/README.md).

## Cut-over plan per app

The steps are in the runbooks; this table gives only the order, the gate and the rollback point.

| App | Wave | Gate before cut-over | Cut-over | Rollback point | Retire the old IdP | State |
|---|---|---|---|---|---|---|
| Clinic Lab Results | 1 | Pre-stage PR merged; pilot test through Entra PASS; UAT `U23` cases 1, 2, 3, 5, 8 PASS | `cutover.mjs cutover` ([`lab/okta-migration`](../okta-migration/README.md)) | `cutover.mjs rollback` until the Okta app is retired (Okta app kept active, assigned, hidden) | After 7 days of zero Okta sign-ins ([runbook](okta-migration-runbook.md) Phase 2, step 5) | Cut over 2026-11-08 (E184); retire not done |
| Clinic Billing | 2 | A service provider exists; pre-stage PR; UAT script PASS | Swap the app's IdP metadata (runbook Phase 2, step 3) | Swap the metadata back; keep the Okta metadata file | Same rule | Not started (blocker in the tracker) |
| Clinic Scheduling (legacy) | 2 | Linked tile built; "no SSO" exception approved | Hide the Okta tile | Show the Okta tile | Same rule | Not started |
| Contoso Claims Viewer | AD FS | `before.json` saved; Entra app applied; UAT `U22` | `cutover.sh entra` ([`lab/adfs`](../adfs/README.md) step 9) | `cutover.sh adfs` while the relying party exists | `19-Remove-Adfs.ps1` after the quiet-period gate (step 10) | AD FS side ran (E140); cut-over not run |

The Okta coexistence itself (Phase 1, Okta trusts Entra) is the safety net for all three clinic apps: its rollback is the Okta routing rule.

## RAID

Identity risks R01 to R19 are in [`risk-register.md`](risk-register.md). The items below are project items only.

| Type | ID | Item | Owner (role) | Action or state |
|---|---|---|---|---|
| Risk | P-R1 | The Okta org still trusts the old tenant after the walk-down rebuild | IAM Engineering | Re-point first ([`RELINK-OKTA-AWS.md`](../../demo/walkdown/RELINK-OKTA-AWS.md)); runbook 23 step 2 |
| Risk | P-R2 | A Conditional Access policy is not yet active on the first sign-ins after it appears | IAM Engineering | Seen once (E184); test again after a minute |
| Risk | P-R3 | ServiceNow personal developer instance is reclaimed or answers 500 | IAM Engineering | Wake it every 2 days (ticket B3); retries in the connector (field note 13) |
| Risk | P-R4 | DC01 cost and its temporary public IP during the AD FS window | IAM Engineering | One window, `enable_adfs_https` back to `false` the same day (runbook 22 step 5) |
| Assumption | P-A1 | The clinic's users exist in HR and reach Entra through the HR feed | HR | Runbook Phase 3 |
| Assumption | P-A2 | An app owner can test without admin rights | App owner | UAT rules |
| Assumption | P-A3 | One person plays every role; tests use test users only | Lab owner | [`STAND-INS.md`](STAND-INS.md) |
| Issue | P-I1 | Clinic Billing has no service provider in the lab | App owner | Wave 2 blocked ([`tracker.md`](../okta-migration/tracker.md)) |
| Issue | P-I2 | Clinic Scheduling's vendor has no SSO | App owner | Linked tile plus an exception |
| Issue | P-I3 | The Entra trials ended 2026-11-26; the Azure subscription is disabled | Lab owner | The walk-down rebuilds in a new tenant ([`RUN-PLAN.md`](../../demo/walkdown/RUN-PLAN.md)) |
| Dependency | P-D1 | The Okta and AWS Terraform roots need their state re-linked | IAM Engineering | [`RELINK-OKTA-AWS.md`](../../demo/walkdown/RELINK-OKTA-AWS.md) |
| Dependency | P-D2 | Claims Viewer cut-over needs DC01, Cloud Sync and the two AD groups in Entra | IAM Engineering | Runbook 22 "Must already exist" |
| Dependency | P-D3 | Clinic Lab Results needs `enable_sso_apps` (chapter 3) first | IAM Engineering | Runbook 23 "Must already exist" |

## Communication

| Who (role) | What | When | How |
|---|---|---|---|
| App business owner | Cut-over date, what changes for users, the rollback point, the UAT script | 5 working days before; again the day before | Email and the UAT ticket |
| App technical owner | The IdP metadata or client settings to change, the window | 5 working days before | The change ticket |
| Users of the app (pilot first) | "You will sign in with your hospital account and MFA from <date>" | 2 days before; on the day | Email; the My Apps tile |
| Service desk | Expected calls (MFA prompt, "you can't access this app"), the rollback contact | 2 days before | The knowledge article on the ticket |
| SOC | The window, so new sign-in patterns are expected | The day before | The change ticket |
| CISO | Status per wave; any risk accepted | Weekly | The status template below |
| Internal audit | The evidence: inventory, cut-over tickets, zero-sign-in report, deletion record | After each wave closes | The evidence pack ([runbook](okta-migration-runbook.md) Phase 4) |

In the lab these messages are not sent: the people are scenario roles. The walk-down shows the tickets.

## Weekly status template

```markdown
# Migration status, week of <date>

Overall: green / amber / red, and one line why.

| App | Wave | Planned cut-over | State | UAT | Next step | Blocker |
|---|---|---|---|---|---|---|
| Clinic Lab Results | 1 | | | | | |
| Clinic Billing | 2 | | | | | |
| Clinic Scheduling (legacy) | 2 | | | | | |
| Contoso Claims Viewer | AD FS | | | | | |

Done this week:
- 

Next week:
- 

New or changed RAID items (ID, one line each):
- 

Decisions needed (who, by when):
- 
```
