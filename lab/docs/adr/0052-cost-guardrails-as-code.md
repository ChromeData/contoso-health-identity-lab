# ADR 0052: The $30 money guard as code

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** Accepted (lab), 2026-12-05. BUILT and tested with mocks, not run: `modules/cost-guardrails` (9 mocked runs), `modules/aws-budget` (6), `lab/scripts/cost/spend_by_day.py` (11 offline tests), the wiring in `envs/dev`, `envs/bootstrap` and `aws` (their full mocked suites pass with the flags off; `envs/dev/tests/additions_platform.tftest.hcl` plans them on).
- **Date:** 2026-12-05
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.

## Context

The hospital's platform team must show that cloud cost is controlled and that an overspend is seen the next day, not at month end. Lab constraint: $30 for the whole run, Azure and AWS together, with no more money after that. RUN-PLAN sets a $30 guard across Azure and AWS and sets the budgets by hand in two portals on Day 2. Hand-made budgets drift, nobody reviews them, and nothing proves their alerts would fire.

## Options considered

| Option | Against |
|---|---|
| Budgets by hand (RUN-PLAN as it is) | Not reviewed, not repeatable, no test |
| Azure spending limit | Only for some offers (free and credit-based); a pay-as-you-go subscription has none (RUN-PLAN, Option A) |
| Budget actions that stop resources (action groups, AWS budget actions) | An automated stop can deallocate DC01 in the middle of a recording and break the tenant state; AWS action-enabled budgets past two cost $0.10 a day |
| **Budgets, alerts, a tag policy and a daily report, as code** | A budget is still only an alarm |

## Decision

1. **Azure budget, `envs/dev`:** $29 a month (RUN-PLAN money guard; first proposed as $27). Actual-cost alerts at $10, $20 and $26, held as 34, 68 and 89 % ($9.86, $19.72, $25.81) and a forecast alert at 100 %. The azurerm provider takes whole percents only (found by the mocked test), so each alert fires at or before its dollar line.
2. **AWS budget, `aws/`:** $1 a month (RUN-PLAN; first proposed as $3), mail at 50 % and 100 % actual and 100 % forecast. No action, no emailed report: both cost money.
3. **Tag policy, `envs/bootstrap`:** every resource carries `cost-owner`, in Audit. Chapter 34 fixes its first finding through a pull request.
4. **Nightly shutdown:** unchanged. DC01 and the Intune VM deallocate at 19:00 Eastern (`auto_shutdown_time` in `modules/dc-vm` and `modules/intune-vm`).
5. **Spend by day:** `spend_by_day.py` beside `plan.json`, read every evening and at the end. It shows which alerts should have fired, and enforces RUN-PLAN's money rule (more than $5 above the plan line) in its exit code. RUN-PLAN runs the script from Day 15.

## Consequences (the honest limits)

- **A budget is an alarm, not a stop.** "Resources aren't affected, and your consumption isn't stopped." (Learn)
- **Cost data is late.** "Typically available within 8-24 hours", budgets "evaluated ... every 24 hours"; a new subscription can wait up to 48 hours for Cost Management. The first real alert can arrive two days after the money is spent. The owner still reads the bills every evening (RUN-PLAN).
- **AWS cost data is late too**, and the AWS account has $0 credit: every AWS cent is real.
- **The AWS report costs $0.01 a run.** Runbook 33 runs it twice (Days 15 and 28): $0.02. The money sum keeps four runs, $0.04, as a ceiling.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| The first Azure alert mail | Mailbox, Azure budget | Arrives after the actual cost passes $9.86; time of mail vs time of spend written in the ticket |
| Real bill vs plan | `spend_by_day.py` on Day 28; Azure invoice and AWS Bills | Total at or under $30; each day's difference to `plan.json` explained |
| Untagged resources | Azure Policy compliance, `lab-cost-owner-tag` | 0 after the chapter 34 fix |

## Sources (checked 2026-12-05)

1. Create and manage budgets (no stop; 8 to 24 h; every 24 h; 48 h for a new subscription; up to five thresholds): https://learn.microsoft.com/en-us/azure/cost-management-billing/costs/tutorial-acm-create-budgets
2. Cost Management pricing ("at no additional cost"): https://azure.microsoft.com/en-us/pricing/details/cost-management/
3. AWS Budgets pricing (alerts free; actions past two $0.10 a day; reports $0.01): https://aws.amazon.com/aws-cost-management/aws-budgets/pricing/
4. AWS Cost Explorer pricing (API $0.01 a request): https://aws.amazon.com/aws-cost-management/aws-cost-explorer/pricing/
5. Azure Policy pricing (no charge on Azure resources): https://azure.microsoft.com/en-us/pricing/details/azure-policy/
