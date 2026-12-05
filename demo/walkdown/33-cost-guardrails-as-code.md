# 33. Cost guardrails as code

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Day 2 and Day 4 (part 1, 45 min) · Day 15 (part 2, 15 min) · Day 28 (part 3, 30 min, after the tear-down) · cost: $0 (budgets and Cost Management are free; the AWS report is $0.01 a run: 2 runs, Days 15 and 28; the money sum keeps 4 runs, $0.04, as a ceiling)

Status: built and tested with mocks, not run in a tenant ([ADR 0052](../../lab/docs/adr/0052-cost-guardrails-as-code.md)).

## Ticket (open it first)

- **Summary:** Ch33: the $30 guard as code: budgets, alerts, a tag policy, spend by day, and the real bill beside the estimate
- **Priority:** Highest
- **Request:** Replace the hand-made Day 2 budgets with code in both clouds, assign the tag policy in Audit, read spend by day against the plan, and after the tear-down show the real bill next to the estimate.
- **Done when:** Both budgets exist from code; the first alert mail (if any) is in the ticket with its delay; the Day 28 report and both bills are attached; the total is at or under $30, or the ticket says by how much it is over and why.

## Must already exist

Chapter 21 (bootstrap, the pipeline). The AWS `idlab-admin` profile works in WSL ([RELINK-OKTA-AWS](RELINK-OKTA-AWS.md)). This replaces RUN-PLAN "Money guard" steps 1 and 2; steps 3 to 6 stay.

## Steps

1. Day 2 [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-33-budget`: `enable_cost_budget = true`, `cost_budget_start_date` = the first of this month; your mail in `terraform.tfvars` (TF_VAR in CI). → Plan: 1 budget of $29; actual alerts at 34 / 68 / 89 % ($10, $20, $26 rounded down) and forecast 100 %. **LIVE**
2. [PC] Azure portal > Subscriptions > Budgets. → `budget-contoso-lab-walkdown`, $29. If it says Cost Management is not ready: a new subscription can wait 48 hours; leave the PR merged and look again on Day 4. **LIVE**
3. Day 4, after [RELINK-OKTA-AWS](RELINK-OKTA-AWS.md) section 3 [PC, WSL] `lab/terraform/aws`: `enable_aws_budget = true` and your mail in `terraform.tfvars`, `terraform plan` (1 to add), `terraform apply`. → AWS Billing > Budgets: `contoso-lab-walkdown`, $1.00. **LIVE**
4. The tag policy goes on with the guardrails in [34](34-policy-guardrails-on.md), step 1 (one bootstrap apply for both). **NOTE**
5. [PC] VS Code: `modules/cost-guardrails/tests` (arrives with the Terraform pull request on Day 0), run `proves_the_9_dollar_alert`. Say why the test's $9 alert is $8.91: the provider takes whole percents. The same rule makes your $10 alert fire at $9.86. **LIVE (offline)**
6. Day 15 [PC, WSL] `python3 lab/scripts/cost/spend_by_day.py --subscription <id> --start <Day 0> --aws`. → One row per day, the plan line, "alerts that should have fired". Compare with your mailbox. **LIVE**
7. Day 28 [PC, WSL] Same command, `--end` = Day 27. [PC] Azure portal > Cost Management > Cost analysis, and AWS Billing > Bills, side by side with the report. → The three totals agree within cents; each over-plan day has a reason. **LIVE**

## Say this (in your own words)

- A budget is an alarm, not a stop: Azure says resources are not affected and spending is not stopped. The stop is me, every evening. (Learn, ADR 0052)
- Cost data arrives 8 to 24 hours late, and budgets are checked once a day, so the first mail can come two days after the money is spent. (Learn)
- The mocked test found that Terraform takes whole percents only, so my $10 alert fires at $9.86: a little early, never late. (`modules/cost-guardrails` tests)

## If it goes wrong

- "Budget can't be created yet": the 48-hour wait for a new subscription. Merge anyway; the apply retries next PR, or apply on Day 4.
- `spend_by_day.py` HTTP 401 from Azure: `az login` again in WSL. A 400: the API version changed; read the error.
- Exit code 1 with "MONEY RULE": do what it says today (merge `enable_dc = false`).

## Undo

PR `enable_cost_budget = false`; `enable_aws_budget = false` in `aws/` and apply; `enable_cost_tag_policy = false` in bootstrap and apply. The tear-down deletes the subscription anyway; delete the AWS budget by hand if `aws/` is not applied again.
