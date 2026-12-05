# 33. Cost guardrails as code

Platform as code · [Contoso Health Identity Lab](../../README.md)

**Budgets in Azure and AWS with mail alerts, a cost-owner tag policy in Audit, and a report of spend by day against the plan. A budget is an alarm, not a stop.**

**Prepared, not run.** Built and tested with mocks for the second run. Nothing here ran in a tenant yet, so there is no clip and no evidence. The runbook says how it will run.

## Where it lives

| | |
|---|---|
| **Code** | The Azure budget and tag policy (arrives with the Terraform pull request on Day 0) · The AWS budget (arrives with the Terraform pull request on Day 0) · [Spend by day](../../lab/scripts/cost/README.md) |
| **Test** | Module tests (mocked) (arrives with the Terraform pull request on Day 0) · [Spend-by-day tests](../../lab/scripts/cost/tests) |
| **Decision** | [ADR 0052: the money guard as code (Proposed)](../../lab/docs/adr/0052-cost-guardrails-as-code.md) |
| **Runbook** | [Walk-down 33](../../demo/walkdown/33-cost-guardrails-as-code.md) |

---

[← 21. The lab in VS Code and GitHub](21-the-lab-in-vs-code-and-github.md) · [All chapters](../../README.md) · [34. Policy guardrails on →](34-policy-guardrails-on.md)
