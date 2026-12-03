# Run plan: rebuild the lab on camera in 30 days

Everything runs on this PC: WSL Ubuntu for the bootstrap, Terraform and scripts; Windows for the browser, VS Code, the camera and the hidden recorder. Day 0 is the first day that a clock or a bill runs. Do all of "Before the clock" first.
Prices and limits were checked on the vendors' public pages on 2026-12-02 and 2026-12-03 (links at the end).

## Before the clock (nothing bills, nothing times out)

| # | Task | Done when |
|---|---|---|
| B1 | Finish the two training packs (`labs\iam-training`): GitHub Actions and Terraform. | You explain the pull-request flow in [19](19-change-access-with-code.md) with no notes. |
| B2 | Import [`jira-tickets.csv`](jira-tickets.csv) into Jira project `KAN`. Check that the site plan is Free. | 43 tickets in `KAN`. |
| B3 | ServiceNow `dev467702`: the HR module is loaded (other branch). Sign in every 2 days so the instance stays awake. | The HR form saves a test hire. |
| B4 | Merge the open code work: this branch, and `feat/servicenow-hr-source` when it is ready. Each one by the bot, you approve. | 0 open pull requests. |
| B5 | Old tenant (free, still signs in): move users off `@contosohealthlab.com`, then delete the domain (Entra admin center > Identity > Settings > Domain names). | The domain shows in no tenant. |
| B6 | GitHub > Actions: disable `config-drift` and `pam harness`. They fail every night against the old tenant. | Both show "Disabled". |
| B7 | **Read the bills.** AWS (root login from Credential Manager, `contoso-lab-aws-root`, by hand in the browser): Billing and Cost Management > Bills. The account is on the **Paid plan with $0 credit**: every AWS cost is real. Azure: the Mac's `az` listed "Azure subscription 1" as **Enabled** on 2026-12-03; open Azure portal > Subscriptions and check that nothing bills. | Both bills written in the B7 ticket. Anything above $1 a month is stopped. |
| B8 | Recording kit: a camera (a phone as a webcam is enough), OBS Studio, the G733 headset. Record 2 minutes, watch it back. | Face, voice and screen are clear in the test file. |
| B9 | WSL clone for the build: `git clone https://github.com/ChromeData/contoso-health-identity-lab ~/contoso-health-identity-lab` in WSL. Its files have LF line ends, so every script and test runs as in CI. VS Code opens it with the WSL extension. | `git -C ~/contoso-health-identity-lab status` is clean. |
| B10 | Prepare the Day 0 branch `kan-d0-free-tier` in the WSL clone: in `lab/terraform/envs/dev/lab.tfvars` set every `enable_*` to `false` except `enable_evidence_store`, every CA state to report-only, `leaver_role_assignment_import_id = ""`. Do not push it yet. | `git diff --stat` shows one file. |
| B11 | Choose the new `LAB_SUFFIX` (4 new characters, not `20f1` or the old one): Key Vault names are global, and the old vaults keep theirs. | The value is in `lab/setup/handback.env`. |
| B12 | **Tools:** `bash lab/setup/install-wsl-tools.sh`, then `--check`. | Every tool shows its pinned version ([BUILD-ON-THIS-PC](BUILD-ON-THIS-PC.md)). |
| B13 | **State home for `okta/` and `aws/`:** the PR in [RELINK-OKTA-AWS](RELINK-OKTA-AWS.md) section 1 (backend block plus a short ADR). | Merged. |
| B14 | **Re-link plan read:** [RELINK-OKTA-AWS](RELINK-OKTA-AWS.md). Write the Okta and AWS id reads as Day 4 and Day 13 tickets. | You can say which objects are imported and which are made fresh. |
| B15 | **Rehearsal:** `bash lab/setup/rehearse-offline.sh` in the WSL clone. | "N of N passed". |
| B16 | **Ported scripts:** run `python3 -I lab/scripts/demo/signin/keychain_shim.py find-generic-password -s contoso-lab-okta-token -w >/dev/null && echo found` in WSL. | "found": the scripts can read Credential Manager. |

**What still needs a sign-in, so it cannot be rehearsed:** see [BUILD-ON-THIS-PC](BUILD-ON-THIS-PC.md), "Not rehearsed". Read it on Day -1.

## Day 0: the order of the clocks

Start before noon. Do each line only when the line before it is done.

| Order | Click | Starts | Lasts | Ready before the click |
|---|---|---|---|---|
| 1 | Microsoft 365 E5 trial sign-up ([SIGNUP-KIT](../../lab/setup/SIGNUP-KIT.md) section 1), in your browser | The new tenant and the E5 clock (Entra ID P2, Intune) | 30 days | B1 to B16 done. Card ready. |
| 2 | M365 admin center > Billing > Your products > E5 > Recurring billing **Off** | Nothing. This stops the trial turning into a paid annual term. | | Line 1 |
| 3 | Entra ID Governance trial (SIGNUP-KIT section 2), then Recurring billing **Off** | The Governance clock | 30 days | Line 2 |
| 4 | Azure **pay-as-you-go** sign-up as `admin@` of the new tenant | The Azure bill (no time limit) | Until you cancel it | Lines 1 to 3 |
| 5 | Porkbun (login in Credential Manager, `contoso-lab-porkbun`): TXT record for `contosohealthlab.com`, then verify it in Entra | Nothing | | B5 |
| 6 | WSL: `lab/setup/after-signup.sh --yes`, then the free-tier PR ([21](21-the-lab-in-vs-code-and-github.md)) | Storage and Key Vault costs (cents a day) | | Line 4. `gh auth status` shows you, not the bot. |

Later clocks: the **Sentinel** trial starts on Day 2 with `enable_sentinel` (31 days, 10 GB a day free). **Bastion** bills by the hour, only on Day 10. **AWS Session Manager** bills by the hour, only on Day 13. Do NOT start: the Defender for Identity trial, Azure OpenAI, the Intune VM. A new tenant is capped at 600 objects for 48 hours (SIGNUP-KIT), so nothing big happens before Day 2.

## Days 1 to 30

DC days (Days 2 to 11) cost the most: keep the domain-controller chapters inside them.

| Day | Build and record | Chapters |
|---|---|---|
| 0 | Sign-ups, domain, bootstrap, first PR (free tier) | 21 (part 1) |
| 1 | Second bootstrap pass (Entra logs). PR: premium flags, all policies report-only. Break-glass keys. | 7 (part 1), 8 |
| 2 | Set both budgets. PR: `enable_dc`, build DC01. PR: ITDR, then Sentinel (evening). PR: PIM tiers. | 9 |
| 3 | Cloud Sync agent. PR: governance. HR source live. | 1, 2 |
| 4 | PR: SSO apps and SCIM. AWS identity source to the new tenant; re-link the `aws/` root (RELINK section 3). ServiceNow SSO and fulfilment. | 3 |
| 5 | Requests, reviews, inventory | 4, 13, 14 |
| 6 | **Slack** | |
| 7 | Mover and leaver (DC on) | 5, 6 |
| 8 | Alarms | 16, 24, 17 |
| 9 | Graduate policies, one PR each. The code change. | 7 (part 2), 19 |
| 10 | AD tiers. Bastion up, record, Bastion down the same hour. | 11, 10 |
| 11 | AD FS (optional). Then PR `enable_dc = false` (DC01 and its NAT gateway go). | 22 |
| 12 | **Slack and checkpoint** (see the drop rule) | |
| 13 | Re-link the `okta/` root (RELINK section 2). AWS admin (Session Manager up and down the same day), Okta clinic. | 12, 23 |
| 14 | Containment, evidence | 18, 15 |
| 15 | Checks, the overview | 20, 21 (part 2) |
| 16 to 19 | **Slack**: re-takes | |
| 20 to 22 | Camera takes and the stitch (no tenant needed) | |
| 23 to 26 | **Slack** | |
| **27** | **Tear down, stop all billing**: [TEAR-DOWN](#tear-down-day-27) | |

That is 17 working days, 10 slack days and the tear-down day. The trials end on Day 30, 3 days after the tear-down.

**Drop rule.** On Day 12, count the chapters still open. If more than 2 are late, drop them in this order and show the earlier record on its chapter page: 22 (the cut-over never ran in the first run either), 10 Bastion part (E186), 12 (`lab/evidence/aws-session-manager/`), 17 live feed (keep the synthetic replay), 23 cut-over (keep the tracker). Never drop 1, 6, 7, 9, 19 or 21. **Money rule:** if the two bills together pass $20 before Day 11, merge `enable_dc = false` that day, and skip the live Session Manager part of 12.

### Tear-down (Day 27)

1. WSL: PR: every `enable_*` flag `false`. Merge, approve the apply.
2. WSL: `terraform state pull` for `okta/` and `aws/` into `%USERPROFILE%\contoso-demo\tfstate\` (RELINK section 1). The state account is deleted next.
3. Azure portal > Resource groups: delete `rg-identity-lab`, `rg-identity-lab-tfstate`, `rg-lab-sandbox` and any `rg-identity-lab-*`. Lift the `lock-tfstate-readonly` lock first.
4. Azure portal > Subscriptions > the subscription > Cancel subscription.
5. M365 admin center > Billing > Your products: both trials show Recurring billing Off.
6. Okta: set the identity provider "Microsoft Entra ID (Contoso Health)" to Inactive. AWS: Session Manager resources are destroyed (`enable_session_manager = false`), Billing shows no running service.
7. Next day: Azure Cost Management and AWS Bills show no new cost.

## Money guard ($30, Azure and AWS together)

| | Azure pay-as-you-go | AWS Paid plan |
|---|---|---|
| What stops spending | **Nothing.** A budget is an alarm: "Resources aren't affected, and your consumption isn't stopped." | **Nothing.** The Free plan credit is gone ($0), so there is no credit stop either. |
| Delay | Cost data 8 to 24 hours late; budgets evaluated every 24 hours; a new subscription can wait up to 48 hours for budgets. | Billing data is not live either: read Bills the next day. |

Set the guard like this:

1. Day 2: Azure portal > Subscriptions > the subscription > Budgets > Add: monthly, **$27**. Alerts on actual cost at $9, $18 and $24, and on forecast at 100 %. Email: you.
2. Day 2: AWS Billing and Cost Management > Budgets > a monthly cost budget of **$3** with an email alert at 100 % (verify on that page that a plain budget alert costs nothing).
3. Every evening: Azure Cost analysis (group by resource) and AWS Bills. 3 minutes. Until Day 2, this is the only guard.
4. Nightly shutdown: DC01 deallocates at 19:00 Eastern by itself (`modules/dc-vm`, `auto_shutdown_time`). Do not change it.
5. Leave out: the Intune VM, Azure OpenAI, Defender for Identity, the evidence store's private endpoint (off by default), Bastion outside its one hour, the NAT gateway outside Days 2 to 11, the AWS audit trail (`enable_audit_baseline`, never applied), Session Manager outside Day 13.
6. Microsoft 365 licences are not in the Azure bill: turn recurring billing off on Day 0, lines 2 and 3.

**Estimate for 30 days.** Azure (eastus2 retail, 2026-12-02): DC01 `Standard_D2als_v7` Windows $0.172 an hour, about 40 hours = $7; NAT gateway about $0.045 an hour for 10 days = about $11, plus its public IP $0.005 an hour; Key Vault private endpoint about $0.01 an hour = about $7; Bastion Premium $0.45 an hour, 1 hour; disks, storage, Logic Apps and logs (the Sentinel trial covers 10 GB a day) about $3. **Azure about $29.** AWS (Paid plan): Session Manager on Day 13 for about 2 hours = 4 interface endpoints at $0.01 an hour each, a `t4g.micro` (about $0.0084 an hour, not confirmed), log ingestion: about $0.15; the patient-portal bucket: cents. **AWS under $1.** **Total about $30.** The NAT and private endpoint rates are from the repo (`modules/dc-vm/main.tf`): Microsoft's page showed no figure on 2026-12-02. Check them in the pricing calculator before Day 0. The guard is tight: the money rule keeps it.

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
