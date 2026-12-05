# lab/scripts/cost: spend by day, beside the plan

**Status: BUILT and tested offline, not run.** ([ADR 0052](../../docs/adr/0052-cost-guardrails-as-code.md), [runbook 33](../../../demo/walkdown/33-cost-guardrails-as-code.md))

`spend_by_day.py` prints one row per day: Azure, AWS, the running total, the plan line from `plan.json`, and how far over or under plan. Under the table it says which Azure budget alerts should have fired by now, so you can check the mails against the numbers. It exits 1 when the money rule (more than $5 above the plan line, until Day 13) or the $30 guard is broken.

| Source | How | Cost |
|---|---|---|
| Azure | Cost Management Query API, daily ActualCost, token from `az` | $0 |
| AWS | `aws ce get-cost-and-usage`, only with `--aws` | $0.01 per run (Cost Explorer pricing, 2026-12-05) |

```bash
python3 lab/scripts/cost/spend_by_day.py --subscription <id> --start <Day 0 date>
python3 lab/scripts/cost/spend_by_day.py --subscription <id> --start <Day 0 date> --aws --aws-profile idlab-admin
python3 -I -m unittest discover -s lab/scripts/cost/tests -v
```

Cost data is 8 to 24 hours late: the last row is never final. The report says so under every table.

The tests (11) use saved responses only. One proves the alert rule: mocked Azure spend that adds up to $9.86 must show the 34 % alert ($10 of $29) as due; $9.85 must show none.
