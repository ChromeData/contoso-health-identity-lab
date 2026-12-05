# C06. Seeing the identity system work: the KPI workbook and its alarms

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Backlog · 1 h 30 min · about $0.02 for the session, $0.60 a month while the alerts exist · needs P1 (E5 trial) for the provisioning logs · **run it before C07** (C07 uses its module and its action group; run the two on following days)

## Ticket (open it first)

- **Summary:** C06: one workbook with the numbers a manager asks for, and an alarm when a number leaves its target
- **Priority:** Medium
- **Request:** Deploy the workbook (hire to account, leaver to disabled, standing admins, review completion, alarms by rule and how many were real) and two alerts. Send the latest KPI snapshot to it.
- **Done when:** The workbook shows every tile with data or "not measured"; a snapshot with a breach raises an email.

## Must already exist

Day 2 (Sentinel or the log-alert path, and an action group). Chapters 1 to 6 ran at least one hire and one leaver, so the provisioning logs have rows. A KPI snapshot from `08-Measure-KPIs.ps1`.

## Steps

1. [PC] PR ([19](../19-change-access-with-code.md)), branch `kan-c06-kpi`: `enable_kpi_workbook = true`, `enable_kpi_alerts = true`, `cloud_action_group_id` = the notify action group, `kpi_sender_principal_ids` = the operator's object id. → The plan adds the workbook, `IdentityKpi_CL`, a DCE, a DCR, one role assignment, two alert rules. **LIVE**
2. [PC, WSL] `pwsh lab/scripts/powershell/08-Measure-KPIs.ps1` (as the operator). → A new file in `lab/evidence/kpis/`. **LIVE**
3. [PC, WSL] `python3 lab/scripts/kpi/send_kpi_snapshot.py lab/evidence/kpis/<new>.json --dry-run`. → One row per KPI; "not-measured" rows have no Value. **LIVE**
4. [PC, WSL] The same with `--endpoint` and `--dcr` from `terraform output -json cloud_backlog` (`kpi_ingestion`), through `lab/scripts/operator/op`. → "rows sent, HTTP 204". **LIVE**
5. [PC] Azure portal > Log Analytics workspaces > `loga-idlab` > Logs: `IdentityKpi_CL | take 20` (rows can take 5 to 10 minutes on the first send). **LIVE**
6. [PC] Azure portal > Monitor > Workbooks > "Contoso identity KPIs". → Six tiles. **LIVE**
7. [PC] Show `lab/kql/identity-kpi-off-target.kql`: the targets are code. **LIVE**
8. [PC, WSL] Breach drill: copy the snapshot, set `admin_standing_users` value to 3, send it. Start a stopwatch. → Within about 75 minutes (hourly rule) an email "a KPI left its target", Severity High row. Write down the time. **LIVE**

## Say this (in your own words)

- Every tile is a query on the workspace; a number that was not measured says so, never 0. (ADR 0085)
- The alarms deploy the same KQL files the test harness checks. (ADR 0085, `modules/identity-kpi-monitoring`)
- In the first run's snapshot, the one leaver that could be matched went from HR to disabled in 2.7 minutes; two more could not be matched. One leaver is not a median. (`lab/evidence/kpis/20261105T151958Z.json`: `"leavers": 1, "unmatched": 2`)

## How long, what it costs

1 h 30 min. The workbook: $0. Alerts: $0.50 a month for the 15-minute rule; the hourly rule is cheaper (verify: the hourly meter was not in the 2026-12-05 price list). Ingestion: about 20 rows a snapshot, far under a cent ($2.76 a GB after the free allowance). DCE and DCR: no charge of their own.

## If it goes wrong

- HTTP 403 on send: the operator lacks Monitoring Metrics Publisher on the DCR, or the role is less than 10 minutes old.
- HTTP 400 on send: the row shape differs from the stream; change the table, the DCR and the script together.
- The alarms tile is empty on the log-alert path: Azure Monitor alerts carry no "real" label; that column stays empty by design.

## Undo and stop all billing

PR `enable_kpi_workbook = false`, `enable_kpi_alerts = false`. The custom table's rows age out with the workspace retention.
