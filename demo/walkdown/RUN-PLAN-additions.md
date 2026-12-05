# Run plan additions: chapters 31 to 35

**Verdict.** The five chapters fit inside the $30 guard: the total goes from about $29.78 to **$29.56**, because the Key Vault private endpoint was priced for 30 days but is deleted on Day 27. They add about 15 hours, placed on slack days and in the DC01 days. Nothing here has run: every chapter is "built and tested with mocks, not run".

**Folded into [RUN-PLAN.md](RUN-PLAN.md) on 2026-12-05. Where they differ, RUN-PLAN wins:** the budgets are $29 and $1 (not $27 and $3), and the tasks P1 to P4 are now B18, B19, D1 and D5. This file keeps the platform agent's working: prices, licences and hours. Tickets: in [`jira-tickets.csv`](jira-tickets.csv).

## Money sum (Azure and AWS, 30-day run)

Rates: Azure Retail Prices API, eastus2, read 2026-12-05 (`prices.azure.com/api/retail/prices`). The NAT gateway and private endpoint rates that RUN-PLAN could not find on Microsoft's page are in the API: NAT gateway "Standard Gateway" $0.045/h, "Standard Private Endpoint" $0.01/h.

| Line | Hours or units | Rate | $ |
|---|---|---|---|
| **RUN-PLAN as written** | | | |
| DC01 `Standard_D2als_v7` Windows | 40 h | $0.172/h | 6.88 |
| NAT gateway, Days 2 to 11 | 240 h | $0.045/h | 10.80 |
| NAT public IP (Standard static) | 240 h | $0.005/h | 1.20 |
| Key Vault private endpoint (RUN-PLAN: 30 days) | 720 h | $0.01/h | 7.20 |
| Bastion Premium, chapter 10 | 1 h | $0.45/h | 0.45 |
| Disks, storage, Logic Apps, logs (RUN-PLAN figure, not re-checked) | | | 3.00 |
| AWS (RUN-PLAN: Session Manager about $0.15, bucket cents) | | | 0.25 |
| **Subtotal** | | | **29.78** |
| **Saving found** | | | |
| Key Vault private endpoint exists Day 0 to the Day 27 tear-down, not 30 days | −72 h | $0.01/h | −0.72 |
| **These chapters** | | | |
| 31: Delinea trial | | $0 | 0.00 |
| 31: the Bastion hour on Day 11 (engine install, check-out logon, uncovered logon; planned since 2026-12-05, no longer a worst case) | 1 h | $0.45/h | 0.45 |
| 31: Distributed Engine traffic through the NAT gateway (estimate, under 0.2 GB) | ≤ 0.2 GB | $0.045/GB | 0.01 |
| 31: DC01 hours on Day 11 | 0 h extra | | 0.00 (uses the AD FS slot; see the break case below) |
| 32: VirtualBox + Windows 11 Enterprise evaluation on the PC | | $0 | 0.00 |
| 33: budgets, Cost Management, tag policy | | $0 | 0.00 |
| 33: AWS Cost Explorer API, 2 report runs planned, 4 as a ceiling | 4 requests | $0.01 | 0.04 |
| 34: Azure Policy, activity-log alerts, the refused vault | | $0 | 0.00 |
| 35: GitHub Actions (public repo), Graph reads | | $0 | 0.00 |
| **Total** | | | **29.56** |

**Where it breaks the guard, exactly:**

- **Chapter 31 with AD FS kept on Day 11:** if the owner also runs chapter 22 (AD FS) that day, DC01 runs about 3 h more: +$0.52 → **$30.08, over by $0.08.** Drop AD FS (it is already first on RUN-PLAN's drop list), or do both inside the planned hours.
- **Chapter 32 on the Azure VM fallback** (`modules/intune-vm`, ADR 0051 option A): 3 h × $0.0416 + about $0.20 disk + a Bastion hour $0.45 = about $0.77 → **$30.33, over by $0.33.** Use it only if the local VM fails, and only inside a Bastion hour that already exists (then +$0.32 → $29.88).
- **AWS at RUN-PLAN's upper bound** ("under $1"): +$0.75 → **$30.31, over by $0.31** with these chapters, $30.53 without the saving. This is RUN-PLAN's own margin, not these chapters'. The $1 AWS budget (chapter 33) mails at $1.00.

Other prices used (2026-12-05): AWS Budgets, "monitor and receive notifications on your budgets free of charge" (AWS Budgets pricing); Cost Explorer API $0.01 a request (Cost Explorer pricing); Azure Cost Management "at no additional cost" (Cost Management pricing); Azure Policy "no charges ... on Azure resources" (Azure Policy pricing); activity-log alerts, no per-rule charge (the lab's `modules/dc-vm` note).

## Licences each chapter relies on

| Ch | Relies on | Status | Source (read 2026-12-05) |
|---|---|---|---|
| 31 | Delinea Secret Server trial: 30 days, 10 users, vault, discovery, password changing, approval workflows, API | Free trial, owner signs up; may need approval | Delinea, "Secret Server free trial" |
| 31 | Session recording | **Not confirmed in the trial**: Delinea calls basic and advanced recording "licensed features". Not run either way: the vault records only sessions it launches, and the launch needs a network path (next row) | Delinea, "Session Recording Overview" |
| 31 | Session launched from the vault to DC01 | **Not run: needs a network path** from the PC to the lab network (the networking chapter's VPN) | ADR 0050 |
| 31 | Entra SAML app: Entra ID Free; group assignment Entra ID P1 | M365 E5 trial | Learn, "Secret Server (On-Premises)" SSO tutorial (updated 2026-06-15); lab `modules/apps` note |
| 32 | Intune Plan 1, Entra ID P1 (Conditional Access, compliant-device grant) | M365 E5 trial | Lab `lab/scripts/intune/README.md`; Learn, Intune supported OS (updated 2026-07-01) |
| 32 | Windows 11 Enterprise evaluation, 90 days, no key, registration | Free; its licence terms are shown at install and were **not read** for this plan | Microsoft Evaluation Center, "Windows 11 Enterprise" |
| 32 | VirtualBox base package GPLv3 (Extension Pack PUEL, not needed) | Free | VirtualBox "Licensing FAQ" (updated 2024-09-12) |
| 33 | Azure budgets and Cost Management; AWS Budgets (mail only) | Free | pricing pages above |
| 34 | Azure Policy on Azure resources | Free | Azure Policy pricing |
| 35 | Maester 3.0.0, MIT; MT.1005 needs Entra ID P1 (Maester catalog) | Free; E5 trial | GitHub `maester365/maester`; PowerShell Gallery (3.0.0, 2026-11-30) |

Microsoft 365 E5 and Entra ID Governance trials are the ones RUN-PLAN already starts on Day 0. No chapter needs anything else.

## Hours

| Ch | Hours | Of which on camera |
|---|---|---|
| 31 | 7.25 (sign-up 0.25, part 1 3, part 2 3, part 3 1) | about 2 |
| 32 | 3 (1.5 is the VM install, no camera) | about 1 |
| 33 | 1.5 | about 0.5 |
| 34 | 2 | about 0.75 |
| 35 | 1.5 | about 0.5 |
| **Total** | **15.25** | **about 4.75** |

## Where they go in the day-by-day schedule

| When | Addition | Why there |
|---|---|---|
| Before the clock | P1: VirtualBox and the ISO; P2: merge, disable `tenant-tests` | Nothing bills; the evaluation clock starts at install, not at download |
| Day 1 | P3: repo Variable `BREAK_GLASS_GROUP_ID` | The group exists after the Day 1 apply |
| Day 2 | **33 part 1** (Azure budget from code) | Replaces RUN-PLAN money-guard step 1. Cost Management can wait 48 h on a new subscription; the PR stays merged |
| Day 4 | 33: AWS budget from `aws/` | Needs the re-linked `aws/` root (RELINK section 3). AWS costs nothing before Day 13 |
| Day 5, evening | **P4: Delinea trial sign-up** (clock starts) | Approval can take a night. The 30 days run Day 6 to about Day 35 |
| Day 6 (slack) | **31 part 1**: SSO, users, folders, approval workflow | Needs no DC01 |
| Day 11 | **31 part 2**: the reconcile account and the Tier-0 secrets (no Bastion); then ONE Bastion hour: the engine on DC01, rotation, check-out with approval, the logon, the uncovered logon alarm; then `enable_dc = false` | Takes the AD FS slot (chapter 22, first on the drop list). Chapter 2 makes the accounts. Moved from Day 10 on 2026-12-05: chapter 10's Bastion hour could not also hold the engine install. Its Bastion hour is now planned, not a worst case |
| Day 12 (checkpoint) | **32** | Needs no DC01; the VM lives on the PC |
| Day 14 | **31 part 3**: audit feed, the PR for the emergency alarm, emergency drill | After the AD work; needs Sentinel (Day 2) |
| Day 15 | **33 part 2**: spend by day | Mid-run check against the plan line |
| Day 16 | **34 part 1**: guardrails in Audit, alerts | Slack days 16 to 19 |
| Day 17 | **34 part 2** (fix by PR, Deny, refusal) and **35** | The compliance scan has had a night |
| Day 27 | Tear-down additions: VirtualBox VM and its device deleted (Intune and Entra); `tenant-tests` disabled; AWS budget deleted or left (free) | The Delinea trial ends by itself; the engine goes with DC01 |
| Day 28 | **33 part 3**: the real bill beside the estimate | Cost data is 8 to 24 h late; RUN-PLAN tear-down step 7 is "next day" too |

The DC01 days stay Days 2 to 11. No addition needs DC01 outside them.

## If time runs short: what to drop first

1. **34** (policy guardrails). The least identity-specific; the module and its tests already show the design.
2. **35, live part.** Keep step 1 (the offline run that catches the drift) on camera.
3. **33 as a chapter.** Set the budgets by hand as RUN-PLAN says; keep the Day 28 bill beside the estimate (that is the honest proof).
4. **32.** Keep CA031 in report-only and its would-block list; drop the VM build.
5. **31, last.** It is the lab's one test of a real vault on the Tier-0 accounts. Inside it, drop in this order: discovery, the audit feed and its alarms. Session recording never runs in this plan (no network path to DC01, backlog N05). Never drop the Entra sign-in and the approved check-out.

## What still needs a person or a sign-in

All of it, live: the Delinea sign-up and its welcome email; the vault's local admin and MFA; the engine install on DC01; the bootstrap applies (33, the tag policy); the `intune/` and `aws/` applies; the VM install; the repo Variable. Every name marked "check" in runbook 31 is confirmed on screen first.
