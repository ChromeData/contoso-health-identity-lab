# 16. Detection in Sentinel

Day 2 (Sentinel on, evening) and Day 8 (record) · 1 h · cost: $0 in the 31-day trial (10 GB a day)

## Ticket (open it first)

- **Summary:** Ch16: detection rules as code; a PIM activation opens a Sentinel incident
- **Priority:** High
- **Request:** Turn on Sentinel with the rules from `lab/kql`, after the Entra logs have reached the workspace, and show one rule opening an incident for a real admin activation.
- **Done when:** Sentinel > Incidents shows the `pim-activation` incident for your activation, with its entities.

## Must already exist

Chapter 7 step 1 (Entra logs flow to `loga-idlab`). Check first, in Log Analytics: `AuditLogs | summarize count() by bin(TimeGenerated, 1h)` has rows.

## Steps

1. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-16-itdr`: `enable_itdr_detections = true` (telemetry only). **LIVE**
2. [PC] A few hours later, PR `kan-16-sentinel`: `enable_sentinel = true`, with `itdr_exclude_rules` holding back every rule whose table is still empty. → **This starts the 31-day Sentinel trial.** **LIVE**
3. [PC] Sentinel > Analytics. → The Contoso rules, Enabled. **LIVE**
4. Day 8 [PC] As the help-desk admin: activate PIM-Tier1-Helpdesk as in chapter 9 step 3, with a reason. **LIVE**
5. [PC] Defender portal > Incidents & alerts > Incidents (or Sentinel > Incidents). → The PIM activation incident, the user entity, the time. **LIVE**
6. [PC] VS Code: [`lab/kql/pim-activation.kql`](../../lab/kql/pim-activation.kql) and its harness cases. **LIVE**

## Say this (in your own words)

- When Sentinel first went live, its 11 rules ran for nine hours on empty tables: I had skipped the second bootstrap pass that exports Entra's logs. Now I check the logs first. (field note 1, E07)
- Sentinel started with 11 lab rules plus Fusion. The four DC01 rules were held back until DC01 rows arrived; then 15 lab rules plus Fusion were on. (E15, E15b)
- How many rules, by date: 29 written, 17 running at the 2026-11-07 read, 11 fired on real events, 6 never fired. Three were written for sources that are gone. (evidence `detection-proof/20261201T051529Z`, `lab/kql/README.md`)

## If it goes wrong

- The apply fails "table has never received data": a rule's table is empty. Add its key to `itdr_exclude_rules` in the same PR.
- No incident after 30 minutes: check that the activation is in `AuditLogs`. Rules run on a schedule.

## Undo

PR `enable_sentinel = false`. The tear-down deletes the workspace.
