# Run plan: rebuild the lab on camera in 30 days

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Everything runs on this PC: WSL Ubuntu for the bootstrap, Terraform and scripts; Windows for the browser, VS Code, the camera and the hidden recorder. Day 0 is the first day that a clock or a bill runs. Do all of "Before the clock" first.

**Core and backlog.** This plan is the core run: chapters 1 to 35. Chapters 1 to 24 ran in the first tenant. Chapters 25 to 35 are prepared, not run: built and tested with mocks. The 25 backlog chapters (N01 to N08, D01 to D09, C01 to C08) are not in this plan and not in the $30 guard: [backlog/README.md](backlog/README.md). This file is the one schedule. [ADDITIONS-IDENTITY](ADDITIONS-IDENTITY.md) (25 to 30) and [RUN-PLAN-additions](RUN-PLAN-additions.md) (31 to 35) keep the working behind it; where they differ, this file wins.
Prices and limits were checked on the vendors' public pages on 2026-12-02 and 2026-12-03 (links at the end).

## Before the clock (nothing bills, nothing times out)

| # | Task | Done when |
|---|---|---|
| B1 | Finish the two training packs (`labs\iam-training`): GitHub Actions and Terraform. | You explain the pull-request flow in [19](19-change-access-with-code.md) with no notes. |
| B2 | Import [`jira-tickets.csv`](jira-tickets.csv) into Jira project `KAN`. Check that the site plan is Free. | 72 tickets in `KAN`. |
| B3 | ServiceNow `dev467702`: the HR module is loaded (PR 311). Sign in every 2 days so the instance stays awake. | The HR form saves a test hire. |
| B4 | PR 311 (this PC build and the ServiceNow HR source) is merged. Merge the docs pull request (`release/docs-now`): the bot merges, you approve. The Terraform pull request (`release/terraform-day0`) waits for Day 0, line 6. | Only the Terraform pull request is open. |
| B5 | Old tenant (free, still signs in): move users off `@contosohealthlab.com`, then delete the domain (Entra admin center > Identity > Settings > Domain names). | The domain shows in no tenant. |
| B6 | GitHub > Actions: disable `config-drift` (until chapter 20, Day 15) and `pam harness` (for the whole run: it tests the earlier PAM build, ADR 0036). They fail every night against the old tenant. | Both show "Disabled". |
| B7 | **Read the bills.** AWS (root login from Credential Manager, `contoso-lab-aws-root`, by hand in the browser): Billing and Cost Management > Bills. The account is on the **Paid plan with $0 credit**: every AWS cost is real. Azure: the Mac's `az` listed "Azure subscription 1" as **Enabled** on 2026-12-03; open Azure portal > Subscriptions and check that nothing bills. | Both bills written in the B7 ticket. Anything above $1 a month is stopped. |
| B8 | Recording kit: a camera (a phone as a webcam is enough), OBS Studio, the G733 headset. Record 2 minutes, watch it back. | Face, voice and screen are clear in the test file. |
| B9 | WSL clone for the build: `git clone https://github.com/ChromeData/contoso-health-identity-lab ~/contoso-health-identity-lab` in WSL. Its files have LF line ends, so every script and test runs as in CI. VS Code opens it with the WSL extension. | `git -C ~/contoso-health-identity-lab status` is clean. |
| B10 | Prepare the Day 0 branch `kan-d0-free-tier` in the WSL clone: in `lab/terraform/envs/dev/lab.tfvars` set every `enable_*` to `false` except `enable_evidence_store`, every CA state to report-only, `leaver_role_assignment_import_id = ""`. Do not push it yet. | `git diff --stat` shows one file. |
| B11 | Choose the new `LAB_SUFFIX` (4 new characters, not `20f1` or the old one): Key Vault names are global, and the old vaults keep theirs. | The value is in `lab/setup/handback.env`. |
| B12 | **Tools:** `bash lab/setup/install-wsl-tools.sh`, then `--check`. | Every tool shows its pinned version ([BUILD-ON-THIS-PC](BUILD-ON-THIS-PC.md)). |
| B13 | **State home for `okta/` and `aws/`:** the PR in [RELINK-OKTA-AWS](RELINK-OKTA-AWS.md) section 1 (backend block plus a short ADR). | Merged. |
| B14 | **Re-link plan read:** [RELINK-OKTA-AWS](RELINK-OKTA-AWS.md). Write the AWS root step and the AWS id reads (section 3) as a Day 4 ticket, and the Okta id reads as a Day 13 ticket. | You can say which objects are imported and which are made fresh, and what root does and does not do. |
| B15 | **Rehearsal:** `bash lab/setup/rehearse-offline.sh` in the WSL clone. | "N of N passed". |
| B16 | **Ported scripts:** run `python3 -I lab/scripts/demo/signin/keychain_shim.py find-generic-password -s contoso-lab-okta-token -w >/dev/null && echo found` in WSL. | "found": the scripts can read Credential Manager. |
| B17 | **AWS root MFA (owner only; your real account).** Sign in as root by hand in the browser (Credential Manager, `contoso-lab-aws-root`). Security credentials > Multi-factor authentication > Assign MFA device: a hardware security key. Today root has a password and an emailed code only (ADR 0025). Only root can switch the AWS identity source on Day 4. No helper does this step. | Security credentials lists the MFA device. Add a capture-log row. |
| B18 | Chapter 32's device: install VirtualBox 7 (base package only). Download the Windows 11 Enterprise evaluation ISO. Make the VM of [32](32-device-health-as-a-gate.md) step 2 and install Windows to the first setup screen (region). Read the licence terms on screen. Take a snapshot, then shut the VM down. Do it at most 50 days before Day 0: the 90-day evaluation starts at install. | The VM boots to the first setup screen with TPM 2.0 and Secure Boot; the snapshot exists; the licence terms allow the use, or the ticket says why not. |
| B19 | After the B4 merge: GitHub > Actions > `tenant-tests` > Disable. It reads the tenant every night; it comes back for chapter 35. | `tenant-tests` shows "Disabled". |
| B20 | Day -1: read the licence pages of chapters 25 to 30 again ([ADDITIONS-IDENTITY](ADDITIONS-IDENTITY.md), first table). | Each line has today's date, or the change is in the ticket. |
| B21 | Chapter 26's phone: Android 14 or later, or iOS 17 or later; Microsoft Authenticator installed; Bluetooth on the phone and the PC. | The OS version is in the ticket; Bluetooth pairs. |
| B22 | Chapter 28's partner: in the FIRST lab tenant (Entra ID Free), turn on security defaults; make `li.chen`, `sam.ortiz` and the group `Contoso-Partner-Physicians` (`li.chen` only). | The tenant id, domain and group object id are in the ticket. No password. |
| B23 | Chapter 27's ServiceNow part: on `dev467702`, create the fields in [`fields.json`](../../lab/servicenow/helpdesk-recovery/fields.json), the script include and the business rule ([README](../../lab/servicenow/helpdesk-recovery/README.md)). Then create `nora.diaz` as a pre-hire, like Sam Rivera ([`lab/hris/README.md`](../../lab/hris/README.md)): a user record and an HR profile with employee number 100499, no Job. Put a mobile phone you control on her HR profile, and one on Grace Mwangi's (the manager callback). Day 3 hires her. | "Recovery state = verified" on an empty incident is refused ("Not verified"). HR profile 100499 exists; both phone fields are filled. |
| B24 | The offline checks of chapters 25 to 35 pass in the WSL clone: [ADDITIONS-IDENTITY](ADDITIONS-IDENTITY.md), "Offline checks", and `lab-tests.yml` (B15 runs most of them). | Every line passes; the Grafana smoke says PASS. |

**What still needs a sign-in, so it cannot be rehearsed:** see [BUILD-ON-THIS-PC](BUILD-ON-THIS-PC.md), "Not rehearsed". Read it on Day -1.

## Day 0: the order of the clocks

Start before noon. Do each line only when the line before it is done.

| Order | Click | Starts | Lasts | Ready before the click |
|---|---|---|---|---|
| 1 | Microsoft 365 E5 trial sign-up ([SIGNUP-KIT](../../lab/setup/SIGNUP-KIT.md) section 1), in your browser | The new tenant and the E5 clock (Entra ID P2, Intune) | 30 days | B1 to B24 done. Card ready. |
| 2 | M365 admin center > Billing > Your products > E5 > Recurring billing **Off** | Nothing. This stops the trial turning into a paid annual term. | | Line 1 |
| 3 | Entra ID Governance trial (SIGNUP-KIT section 2), then Recurring billing **Off** | The Governance clock | 30 days | Line 2 |
| 4 | Azure **pay-as-you-go** sign-up as `admin@` of the new tenant | The Azure bill (no time limit) | Until you cancel it | Lines 1 to 3 |
| 5 | Porkbun (login in Credential Manager, `contoso-lab-porkbun`): TXT record for `contosohealthlab.com`, then verify it in Entra | Nothing | | B5 |
| 6 | WSL: `lab/setup/after-signup.sh --yes`. Then `az storage container create --name tfstate-clinic --account-name <state account> --auth-mode login` (the `okta/` and `aws/` state home, [RELINK](RELINK-OKTA-AWS.md) section 1). Then `gh auth logout` ([21](21-the-lab-in-vs-code-and-github.md) step 3a). Then the free-tier PR ([21](21-the-lab-in-vs-code-and-github.md)). Then the Terraform pull request `release/terraform-day0` (the new chapters' code; every new flag is off, so its plan adds nothing): the bot merges, you approve the PR and the apply | Storage and Key Vault costs (cents a day) | | Line 4. `gh auth status` shows you, not the bot (step C needs you). After step C, it shows no login. |

Later clocks: the **Sentinel** trial starts on Day 2 with `enable_sentinel` (31 days, 10 GB a day free). **Bastion** bills by the hour, only on Day 10 and Day 11 (one hour each). **AWS Session Manager** bills by the hour, only on Day 13. The **Delinea Secret Server trial** (30 days) starts on the evening of Day 5 (D5). The **Windows 11 evaluation** (90 days) starts at the B18 install. Do NOT start: the Defender for Identity trial, Azure OpenAI, the Intune VM. A new tenant is capped at 600 objects for 48 hours (SIGNUP-KIT), so nothing big happens before Day 2.

## Days 1 to 30

DC days (Days 2 to 11) cost the most: keep the domain-controller chapters inside them.

| Day | Build and record | Chapters |
|---|---|---|
| 0 | Sign-ups, domain, bootstrap, first PR (free tier), then the Terraform pull request | 21 (part 1) |
| 1 | Second bootstrap pass (Entra logs). PR: premium flags, all policies report-only. Break-glass keys. Repo variable `BREAK_GLASS_GROUP_ID` (D1). | 7 (part 1), 8 |
| 2 | PR: the Azure budget from code (33, part 1). PR: `enable_dc` with the Run Command alarm mail, build DC01. PR: ITDR, then Sentinel (evening). PR: PIM tiers. | 33 (part 1), 9 |
| 3 | In this order: Cloud Sync agent and both sync configurations. HR source live, then the roster load ([01](01-hr-hires-an-employee.md), "Before the hire", H1 to H7). PR: governance. The code change (19): the cloud engineer package, before anyone is hired. Then H8 and the hire. Each apply after the roster load is green: the automatic access rules need workers with a hire date. Off camera, after the hire: `node lab/hris/servicenow/hr-actions.mjs hire --id 100499 --job "Registered Nurse" --dept Nursing --manager 200015` (Nora Diaz, the test user of 27 and 30; B23). | 19, 1, 2 |
| 4 | PR: SSO apps and SCIM. **The AWS root step** (you, off camera, MFA from B17): the identity source to the new tenant (RELINK section 3a), then `idlab-labadmin` replaces root (3b). Re-link the `aws/` root (RELINK section 3). ServiceNow SSO and fulfilment. AWS budget from code (33, step 3). | 3, 33 (AWS) |
| 5 | Requests, reviews, inventory. Evening: the Delinea trial sign-up (D5; its 30 days run to about Day 35). | 4, 13, 14 |
| 6 | The vault, part 1: SSO, users, folders, the approval workflow, the feed names and `vault_feed_v2_columns` (no DC01). Rest of the day: slack. | 31 (part 1) |
| 7 | Mover and leaver (DC on) | 5, 6 |
| 8 | Alarms. The break-glass drill sign-in again, now that Sentinel is on ([08](08-break-glass-accounts.md) step 8). | 16, 24, 17, 8 (step 8) |
| 9 | Graduate policies, one PR each. | 7 (part 2) |
| 10 | AD tiers. Bastion up, record, Bastion down the same hour. The AD half of containment (18, step 7). | 11, 10, 18 (step 7) |
| 11 | The vault, part 2. Before Bastion: the reconcile account and the two Tier-0 secrets in the vault (no DC01 desktop). Then ONE Bastion hour: the engine on DC01, rotate, check-out with approval, the logon, the alarm on an uncovered logon ([31](31-a-real-pam-vault.md) steps 9 to 12, and what to skip if the hour runs short). Then PR `enable_dc = false` (DC01 and its NAT gateway go). AD FS (22) only if it fits inside these DC01 hours: see the money sum. | 31 (part 2), 22 (optional) |
| 12 | **Checkpoint** (see the drop rule). Device health on the PC's VM (no DC01). | 32 |
| 13 | Re-link the `okta/` root (RELINK section 2). AWS admin (Session Manager up and down the same day), Okta clinic. | 12, 23 |
| 14 | Containment, evidence. The vault, part 3: the audit feed, the PR for the emergency alarm, the emergency drill. | 18, 15, 31 (part 3) |
| 15 | Checks, the overview. Spend by day against the plan line (33, part 2). | 20, 21 (part 2), 33 (part 2) |
| 16 | Identity for AI agents. Policy guardrails, part 1 (Audit, alerts). | 25, 34 (part 1) |
| 17 | A passkey on a phone. Policy guardrails, part 2 (fix by PR, one Deny). The tenant's settings as tests. | 26, 34 (part 2), 35 |
| 18 | Safe account recovery | 27 |
| 19 | Guest and partner access (the review needs the next day too) | 28 |
| 20 | Guest access, day 2 (5 minutes). Access between applications. | 28, 29 |
| 21 | OpenID Connect: Grafana and AWS | 30 |
| 22 to 26 | Camera takes and the stitch (no tenant needed). Re-takes in the same days if a chapter needs one. | |
| **27** | **Tear down, stop all billing**: [TEAR-DOWN](#tear-down-day-27) | |
| 28 | The real bill beside the estimate (cost data is a day late). | 33 (last step) |

That is 22 working days (Days 0 to 21), 5 days for camera takes and re-takes (22 to 26), the tear-down (27) and the bill check (28). The slack is half of Day 6 and the re-take time in Days 22 to 26, so the Day 12 drop rule matters. The trials end on Day 30, 3 days after the tear-down. The Sentinel trial (from Day 2, 31 days) covers the alarms of 25, 27, 28 and 29. The Delinea trial (from Day 5) ends by itself.

**Drop rule.** On Day 12, count the chapters still open. If more than 2 are late, drop chapters in this order. A dropped chapter 25 to 35 stays "prepared, not run" on its page; a dropped chapter 1 to 24 shows the earlier record on its page.

1. 22 (the cut-over never ran in the first run either; it also keeps the money sum under $30).
2. 34, policy guardrails (the module and its tests show the design).
3. 30, the AWS half, then the Grafana half (23 and 29 already show OpenID Connect).
4. 35, the live part (keep the offline run that catches the drift).
5. 33 as a chapter: set the budgets by hand (money guard steps 1 and 2), keep the Day 28 bill beside the estimate.
6. 28 (a second tenant, two days, one open billing question).
7. 10, the Bastion part (E186). 12 (`lab/evidence/aws-session-manager/`). 17, the live feed (keep the synthetic replay). 23, the cut-over (keep the tracker).
8. 27 (a manual ServiceNow install; REST to `dev467702` failed with 401 before).
9. 29. Then 32 (keep CA031 in report-only and its would-block list). Then 25.
10. 31, last of all. Inside it, drop discovery, then the audit feed and its alarms; keep the Entra sign-in and the approved check-out. Session launch and recording never run in this plan: the vault has no network path to DC01 (backlog N05).

Never drop 1, 6, 7, 9, 19, 21 or 26. Chapter 26 closes half of the first run's gap: CA002 is enforced; CA021 stays report-only (ADR 0020).

 
**Money rule:** the plan's own spend, Azure and AWS together, is about $10 by Day 5, $16 by Day 8 and $24 by Day 11 (the estimate below: NAT gateway and its IP about $1.20 a day on Days 2 to 11, the private endpoint $0.24 a day, DC01 $0.17 an hour while on). If the bills (read the next day) are more than $5 above that curve, merge `enable_dc = false` that day, and skip the live Session Manager part of 12. From Day 15, `lab/scripts/cost/spend_by_day.py` checks the same rule ([33](33-cost-guardrails-as-code.md)).

### Tear-down (Day 27)

1. WSL: PR: every `enable_*` flag `false`. Merge, approve the apply.
2. WSL: `terraform state pull` for `okta/` and `aws/` into `%USERPROFILE%\contoso-demo\tfstate\` (RELINK section 1). The state account is deleted next.
3. Azure portal > Resource groups: delete `rg-identity-lab`, `rg-identity-lab-tfstate`, `rg-lab-sandbox` and any `rg-identity-lab-*`. Lift the `lock-tfstate-readonly` lock first.
4. Azure portal > Subscriptions > the subscription > Cancel subscription.
5. M365 admin center > Billing > Your products: both trials show Recurring billing Off.
6. Okta: set the identity provider "Microsoft Entra ID (Contoso Health)" to Inactive. AWS: Session Manager resources are destroyed (`enable_session_manager = false`), Billing shows no running service.
7. The additions: delete chapter 32's VM on this PC and its device in Intune and Entra; disable `tenant-tests` again; the AWS budget can stay (it is free). The Delinea trial ends by itself; its engine went with DC01.
8. Next day (Day 28): Azure Cost Management and AWS Bills show no new cost. Chapter 33's last step puts the real bill beside the estimate.

## Money guard ($30, Azure and AWS together)

| | Azure pay-as-you-go | AWS Paid plan |
|---|---|---|
| What stops spending | **Nothing.** A budget is an alarm: "Resources aren't affected, and your consumption isn't stopped." | **Nothing.** The Free plan credit is gone ($0), so there is no credit stop either. |
| Delay | Cost data 8 to 24 hours late; budgets evaluated every 24 hours; a new subscription can wait up to 48 hours for budgets. | Billing data is not live either: read Bills the next day. |

Set the guard like this:

1. Day 2: the Azure budget from code, chapter 33 step 1 (`enable_cost_budget`): monthly **$29**, just below the Azure part of the estimate below ($29.27; the rest is AWS), so the forecast alert at 100 % is the first warning and can fire on the plan's own spend, alerts on actual cost at $10, $20 and $26, and on forecast at 100 %, mail to you. The provider takes whole percents (34, 68, 89 %), so the alerts fire at $9.86, $19.72 and $25.81: a little early, never late. If chapter 33 is dropped, make the same budget by hand: Azure portal > Subscriptions > the subscription > Budgets > Add.
2. Day 2: AWS Billing and Cost Management > Budgets > a monthly cost budget of **$1** with an email alert at 100 % (verify on that page that a plain budget alert costs nothing). Day 4, after the `aws/` re-link: the same budget from code (chapter 33 step 3); then delete the hand-made one.
3. Every evening: Azure Cost analysis (group by resource) and AWS Bills. 3 minutes. Until Day 2, this is the only guard.
4. Nightly shutdown: DC01 deallocates at 19:00 Eastern by itself (`modules/dc-vm`, `auto_shutdown_time`). Do not change it.
5. Leave out: the Intune VM in Azure (chapter 32 uses a VM on this PC), Azure OpenAI, Defender for Identity, the evidence store's private endpoint (off by default), Bastion outside its two planned hours (Days 10 and 11), the NAT gateway outside Days 2 to 11, the AWS audit trail (`enable_audit_baseline`, never applied), Session Manager outside Day 13.
6. Microsoft 365 licences are not in the Azure bill: turn recurring billing off on Day 0, lines 2 and 3.

**Money sum for the whole core run (chapters 1 to 35).** Rates: the Azure retail prices API, eastus2, read 2026-12-05 (the NAT gateway and private endpoint rates are there too); AWS from its pricing pages. Chapters 25 to 30 cost $0 (they run on this PC or on free features); chapter 32's device is a VM on this PC.

| Line | Hours or units | Rate | $ |
|---|---|---|---|
| DC01 `Standard_D2als_v7` Windows | 40 h | $0.172/h | 6.88 |
| NAT gateway, Days 2 to 11 | 240 h | $0.045/h | 10.80 |
| NAT public IP | 240 h | $0.005/h | 1.20 |
| Key Vault private endpoint, Day 0 to the Day 27 tear-down | 648 h | $0.01/h | 6.48 |
| Bastion Premium, chapter 10 | 1 h | $0.45/h | 0.45 |
| Disks, storage, Logic Apps, logs (the Sentinel trial covers 10 GB a day) | | | 3.00 |
| AWS: Session Manager on Day 13 (4 endpoints, about 2 h), logs, the patient-portal bucket | | | 0.25 |
| 31: the Bastion hour on Day 11 (the engine install, the check-out logon, the uncovered logon) | 1 h | $0.45/h | 0.45 |
| 31: the vault engine's traffic through the NAT gateway | under 0.2 GB | $0.045/GB | 0.01 |
| 33: AWS Cost Explorer API, 2 report runs planned, 4 as a ceiling | 4 requests | $0.01 | 0.04 |
| 25 to 30, 32, 34, 35; the Delinea trial; budgets, Cost Management, Azure Policy, alerts on the activity log | | | 0.00 |
| **Total** | | | **29.56** |

**Where it goes over $30, exactly** (from [RUN-PLAN-additions](RUN-PLAN-additions.md)):

- Chapter 22 (AD FS) on Day 11 beside chapter 31: DC01 runs about 3 h more, +$0.52: **$30.08**. So 22 is first in the drop order, and runs only inside the planned DC01 hours.
- Chapter 32 on the Azure VM fallback (`modules/intune-vm`): about +$0.77: **$30.33**. Use it only if the VM on this PC fails, and only inside a Bastion hour that already exists (then $29.88).
- AWS at the top of its range ("under $1"): +$0.75: **$30.31**. The $1 AWS budget mails at 100 %.

The guard is tight: the money rule above keeps it. Check the NAT and private endpoint rates in the pricing calculator before Day 0.

## Option A or B

| | A: new tenant, new trials | B: upgrade the old subscription, buy licences |
|---|---|---|
| Licences | Trials, $0 (25 users, 30 days). | Entra ID P2 $10 and ID Governance $7 per user per month, paid yearly: at least about $204 a year for one user. A second trial of the same product in the old tenant is not documented: plan as if refused. |
| Azure | Pay-as-you-go in the new tenant. A second **free** account under another email breaks the offer terms ("limited to one Azure free account per eligible customer"); Microsoft can refuse or close it. | Upgrade the disabled Free Trial to pay-as-you-go. |
| Clock | 30 days from Day 0 | None for Azure; licence term is a year |
| Work | Full rebuild: that is the walk-down. Re-point Okta and AWS, move the domain. | The old tenant is already built: a plan says "No changes", so a rebuild needs a destroy first. |
| Risk | The $30 guard is tight. New passkeys, new operator certificate. | Breaks the $30 guard on day one. |

**Recommendation: A, with a pay-as-you-go Azure subscription in the new tenant, not a second free account.** It is the only route that stays near $30, it keeps to the offer terms, and a rebuild from zero is what the video must show.

Sources (checked 2026-12-02, AWS 2026-12-03): [Azure spending limit](https://learn.microsoft.com/en-us/azure/cost-management-billing/manage/spending-limit) · [Azure free account offer](https://azure.microsoft.com/en-us/pricing/offers/ms-azr-0044p/) · [Budgets](https://learn.microsoft.com/en-us/azure/cost-management-billing/costs/tutorial-acm-create-budgets) · [Sentinel free trial](https://learn.microsoft.com/en-us/azure/sentinel/billing) · [Microsoft 365 trials](https://learn.microsoft.com/en-us/microsoft-365/commerce/try-or-buy-microsoft-365) · [Entra pricing](https://www.microsoft.com/en-us/security/business/microsoft-entra-pricing) · [AWS PrivateLink pricing](https://aws.amazon.com/privatelink/pricing/) · VM and Bastion rates: the [Azure retail prices API](https://prices.azure.com/api/retail/prices).
