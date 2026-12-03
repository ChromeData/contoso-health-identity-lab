# Run plan: rebuild the lab on camera in 30 days

Day 0 is the first day that a clock or a bill runs. Do all of "Before the clock" first.
Prices and limits were checked on Microsoft's public pages on 2026-12-02 (links at the end).

## Before the clock (nothing bills, nothing times out)

| # | Task | Done when |
|---|---|---|
| B1 | Finish the two training packs (`labs\iam-training`): GitHub Actions and Terraform. | You explain the pull-request flow in [19](19-change-access-with-code.md) with no notes. |
| B2 | Import [`jira-tickets.csv`](jira-tickets.csv) into Jira project `KAN`. Check that the site plan is Free. | 38 tickets in `KAN`: one per chapter, 11 "Before", 3 "Day". |
| B3 | ServiceNow `dev467702`: the HR module is loaded (other branch). Sign in every 2 days so the instance stays awake. | The HR form saves a test hire. |
| B4 | Merge the open code work: this branch, and `feat/servicenow-hr-source` when it is ready. Each one by the bot, you approve. | 0 open pull requests. |
| B5 | Old tenant (free, still signs in): move users off `@contosohealthlab.com`, then delete the domain (Entra admin center > Identity > Settings > Domain names). | The domain shows in no tenant. |
| B6 | GitHub > Actions: disable `config-drift` and `pam harness`. They fail every night against the old tenant. | Both show "Disabled". |
| B7 | AWS Billing console (root login, on the Mac): read the Free plan credit left and its end date. | Both numbers written in the B7 ticket. |
| B8 | Recording kit on this PC: a camera (a phone as a webcam is enough), OBS Studio, the G733 headset. Record 2 minutes, watch it back. | Face, voice and screen are clear in the test file. |
| B9 | Rehearse the bootstrap with no sign-in: `lab/setup/after-signup.sh` (dry run) on the Mac. | It prints steps A to F. |
| B10 | Prepare the Day 0 branch `kan-d0-free-tier`: in `lab/terraform/envs/dev/lab.tfvars` set every `enable_*` to `false` except `enable_evidence_store`, every CA state to report-only, `leaver_role_assignment_import_id = ""`. Do not push it yet. | `git diff --stat` shows one file. |
| B11 | Write down the new `LAB_SUFFIX` (4 new characters, not `20f1` or the old one): Key Vault names are global, and the old vaults keep theirs. | The value is in `handback.env` on the Mac. |

**Which machine.** The Mac does the bootstrap and every step that needs a Mac-only login or tool: Porkbun (domain), AWS root and `aws sso`, Terraform state access, the operator certificate, `envs/operator`. This PC does the hidden recorder, the camera, VS Code, `bot-gh`, the portals and Splunk (WSL). Each runbook step says `[Mac]` or `[PC]`. If the Mac is not available, use the fallback in [BOOTSTRAP-ON-WINDOWS.md](BOOTSTRAP-ON-WINDOWS.md).

**What moves between the machines.** Secrets: the lab already copied the Mac Keychain to this PC's Credential Manager once (2026-11-15), as `contoso-lab:<service>:<account>` ([`wincred.py`](../../lab/scripts/demo/signin/wincred.py) reads and writes that format; the copy tool is not in the repo). Do the same for each new secret of the new tenant (operator certificate, admin passkeys, Okta token if it changes), one item at a time, on STDIN. Identifiers only (no secret): `lab/setup/handback.env` and the three `terraform.tfvars` files, by hand. The `envs/` Terraform state stays in Azure Storage, so nothing to copy; the `okta/` and `aws/` roots keep their state on the Mac, so apply them only there. Do passkey sign-ins on one machine only (the PC): the sign count must rise in one place.

## Day 0: the order of the clocks

Start before noon. Do each line only when the line before it is done.

| Order | Click | Starts | Lasts | Ready before the click |
|---|---|---|---|---|
| 1 | Microsoft 365 E5 trial sign-up ([SIGNUP-KIT](../../lab/setup/SIGNUP-KIT.md) section 1) [Mac] | The new tenant and the E5 clock (Entra ID P2, Intune) | 30 days | B1 to B11 done. Card ready. |
| 2 | M365 admin center > Billing > Your products > E5 > Recurring billing **Off** | Nothing. This stops the trial turning into a paid annual term. | | Line 1 |
| 3 | Entra ID Governance trial (SIGNUP-KIT section 2), then Recurring billing **Off** | The Governance clock | 30 days | Line 2 |
| 4 | Azure **pay-as-you-go** sign-up as `admin@` of the new tenant | The Azure bill (no time limit) | Until you cancel it | Lines 1 to 3 |
| 5 | Porkbun: TXT record for `contosohealthlab.com`, then verify it in Entra [Mac] | Nothing | | B5 |
| 6 | `lab/setup/after-signup.sh --yes` [Mac], then the free-tier PR ([21](21-the-lab-in-vs-code-and-github.md)) | Storage and Key Vault costs (cents a day) | | Line 4. `gh auth status` shows you, not the bot. |

Later clocks: the **Sentinel** trial starts on Day 2 with `enable_sentinel` (31 days, 10 GB a day free). **Bastion** bills by the hour, only on Day 10. Do NOT start: the Defender for Identity trial, Azure OpenAI, the Intune VM. A new tenant is capped at 600 objects for 48 hours (SIGNUP-KIT), so nothing big happens before Day 2.

## Days 1 to 30

DC days (Days 2 to 11) cost the most: keep the domain-controller chapters inside them.

| Day | Build and record | Chapters |
|---|---|---|
| 0 | Sign-ups, domain, bootstrap, first PR (free tier) | 21 (part 1) |
| 1 | Second bootstrap pass (Entra logs). PR: premium flags, all policies report-only. Break-glass keys. | 7 (part 1), 8 |
| 2 | Set the budget. PR: `enable_dc`, build DC01. PR: ITDR, then Sentinel (evening). PR: PIM tiers. | 9 |
| 3 | Cloud Sync agent. PR: governance. HR source live. | 1, 2 |
| 4 | PR: SSO apps and SCIM. AWS root apply. ServiceNow SSO and fulfilment. | 3 |
| 5 | Requests, reviews, inventory | 4, 13, 14 |
| 6 | **Slack** | |
| 7 | Mover and leaver (DC on) | 5, 6 |
| 8 | Alarms | 16, 24, 17 |
| 9 | Graduate policies, one PR each. The code change. | 7 (part 2), 19 |
| 10 | AD tiers. Bastion up, record, Bastion down the same hour. | 11, 10 |
| 11 | AD FS (optional). Then PR `enable_dc = false` (DC01 and its NAT gateway go). | 22 |
| 12 | **Slack and checkpoint** (see the drop rule) | |
| 13 | AWS admin, Okta clinic | 12, 23 |
| 14 | Containment, evidence | 18, 15 |
| 15 | Checks, the overview | 20, 21 (part 2) |
| 16 to 19 | **Slack**: re-takes | |
| 20 to 22 | Camera takes and the stitch (no tenant needed) | |
| 23 to 26 | **Slack** | |
| **27** | **Tear down, stop all billing**: [TEAR-DOWN](#tear-down-day-27) | |

That is 17 working days, 10 slack days and the tear-down day. The trials end on Day 30, 3 days after the tear-down.

**Drop rule.** On Day 12, count the chapters still open. If more than 2 are late, drop them in this order and show the earlier record on its chapter page: 22 (the cut-over never ran in the first run either), 10 Bastion part (E186), 12 (`lab/evidence/aws-session-manager/`), 17 live feed (keep the synthetic replay), 23 cut-over (keep the tracker). Never drop 1, 6, 7, 9, 19 or 21. **Money rule:** if the bill passes $20 before Day 11, merge `enable_dc = false` that day.

### Tear-down (Day 27)

1. [PC] PR: every `enable_*` flag `false`. Merge, approve the apply.
2. [Mac] Azure portal > Resource groups: delete `rg-identity-lab`, `rg-identity-lab-tfstate`, `rg-lab-sandbox` and any `rg-identity-lab-*`. Lift the `lock-tfstate-readonly` lock first.
3. [Mac] Azure portal > Subscriptions > the subscription > Cancel subscription.
4. [Mac] M365 admin center > Billing > Your products: both trials show Recurring billing Off.
5. [PC] Okta: set the identity provider "Microsoft Entra ID (Contoso Health)" to Inactive. AWS: stop the Session Manager instance.
6. Next day: Cost Management shows no new cost.

## Money guard ($30)

| | Option A route (recommended): pay-as-you-go in the new tenant | A free account |
|---|---|---|
| What stops spending | **Nothing.** A budget is an alarm: "Resources aren't affected, and your consumption isn't stopped." | The spending limit is a hard stop, but at the $200 credit, not at $30. VMs are stopped and deallocated. |
| Delay | Cost data arrives 8 to 24 hours late. Budgets are evaluated every 24 hours. A new subscription can wait up to 48 hours for budgets. | Same |

Set the guard like this:

1. Day 2 [Mac]: Azure portal > Subscriptions > the subscription > Budgets > Add: monthly, $30. Alerts on actual cost at 33 % ($10), 66 % ($20) and 90 % ($27), and on forecast cost at 100 %. Email: you.
2. Every evening [PC]: Cost Management > Cost analysis, group by resource. 2 minutes. Until Day 2, this is the only guard.
3. Nightly shutdown: DC01 deallocates at 19:00 Eastern by itself (`modules/dc-vm`, `auto_shutdown_time`). Do not change it.
4. Leave out: the Intune VM, Azure OpenAI, Defender for Identity, the evidence store's private endpoint (off by default), Bastion outside its one hour, the NAT gateway outside Days 2 to 11.
5. Microsoft 365 licences are not in the Azure bill: turn recurring billing off on Day 0, lines 2 and 3.

**Estimate for 30 days** (eastus2 retail, 2026-12-02): DC01 `Standard_D2als_v7` Windows $0.172 an hour, about 40 hours = $7. NAT gateway about $0.045 an hour for 10 days = about $11, plus its public IP $0.005 an hour. Key Vault private endpoint about $0.01 an hour = about $7. Bastion Premium $0.45 an hour, 1 hour. Disks, storage, Logic Apps and logs (Sentinel trial covers 10 GB a day) about $3. **Total about $29.** The NAT and private endpoint rates are from the repo (`modules/dc-vm/main.tf`) and are not confirmed: Microsoft's price page showed no figure on 2026-12-02. Check them in the pricing calculator before Day 0. The guard is tight: the money rule above is what keeps it.

## Option A or B

| | A: new tenant, new trials | B: upgrade the old subscription, buy licences |
|---|---|---|
| Licences | Trials, $0 (25 users, 30 days). | Entra ID P2 $10 and ID Governance $7 per user per month, paid yearly: at least about $204 a year for one user. A second trial of the same product in the old tenant is not documented: plan as if refused. |
| Azure | Pay-as-you-go in the new tenant. A second **free** account under another email breaks the offer terms ("limited to one Azure free account per eligible customer"); Microsoft can refuse or close it. | Upgrade the disabled Free Trial to pay-as-you-go. |
| Clock | 30 days from Day 0 | None for Azure; licence term is a year |
| Work | Full rebuild: that is the walk-down. Re-point Okta, move the domain. | The old tenant is already built: a plan says "No changes", so a rebuild needs a destroy first. |
| Risk | The $30 guard is tight. New passkeys, new operator certificate. | Breaks the $30 guard on day one. |

**Recommendation: A, with a pay-as-you-go Azure subscription in the new tenant, not a second free account.** It is the only route that stays near $30, it keeps to the offer terms, and a rebuild from zero is what the video must show.

Sources (checked 2026-12-02): [Azure spending limit](https://learn.microsoft.com/en-us/azure/cost-management-billing/manage/spending-limit) · [Azure free account offer](https://azure.microsoft.com/en-us/pricing/offers/ms-azr-0044p/) · [Budgets](https://learn.microsoft.com/en-us/azure/cost-management-billing/costs/tutorial-acm-create-budgets) · [Sentinel free trial](https://learn.microsoft.com/en-us/azure/sentinel/billing) · [Microsoft 365 trials](https://learn.microsoft.com/en-us/microsoft-365/commerce/try-or-buy-microsoft-365) · [Entra pricing](https://www.microsoft.com/en-us/security/business/microsoft-entra-pricing) · VM and Bastion rates: the [Azure retail prices API](https://prices.azure.com/api/retail/prices).
