# ADR 0085: The identity KPIs as an Azure Monitor workbook, with an alarm when a number leaves its target

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** BUILT (2026-12-05): `modules/identity-kpi-monitoring` passes 6 mocked runs; `send_kpi_snapshot.py` passes 5 tests on a real snapshot (`lab/evidence/kpis/20261105T151958Z.json`); the two new rules have 11 harness cases that pass `harness.py check` offline. Not run on a Kusto engine or a workspace.
- **Date:** 2026-12-05
- **Scope:** Contoso Health lab scenario. Backlog chapter C06.

## Context

The lab measures its KPIs with `08-Measure-KPIs.ps1` and writes a one-pager (`lab/evidence/kpis/`). A manager does not open a JSON file. They ask five things: how long from hire to account, how long from leaver to disabled, how many admins hold standing access, how many reviews were done, and how many alarms were real. They also want to hear about a number that went wrong without asking.

## Options considered

1. **Azure Monitor workbook as code** (`azurerm_application_insights_workbook`) over the lab workspace, plus the KPI snapshots in a custom table, plus log search alerts.
2. **Power BI.** Familiar to managers; a licence per viewer, and the report is not code in this repo.
3. **Grafana (Azure Managed Grafana).** Hourly charge per instance.
4. **Keep the one-pager.** Accurate but pulled by hand, and no alarm.

## Decision

Option 1:

- **Two sources, one page.** Log-derived numbers come from `AADProvisioningLogs` (hire to account, leaver to disabled, sync health) and `SecurityIncident` (alarms by rule; "real" = closed as True positive). Snapshot numbers (standing admins, just-in-time share, review completion, NHI findings) come from `08-Measure-KPIs.ps1`, sent row by row to **`IdentityKpi_CL`** by `send_kpi_snapshot.py` through a DCR (the same Logs Ingestion pattern as `VaultCheckout_CL`).
- **"Not measured" is never 0.** The sender drops `Value` for a KPI that was not measured; the workbook shows the status; the alarm reports it as its own row.
- **The workbook reads the committed KQL files** in `lab/monitoring/workbooks/identity-kpis/`; the alerts deploy the committed `lab/kql/` rules, the same text the harness cases test.
- **Targets live in code** (`identity-kpi-off-target.kql`): standing admins <= 1, just-in-time >= 90 %, review completion >= 95 %, leaver to disabled <= 30 minutes (operating model, section 3), NHI findings 0, privileged service principals <= 2. Hire to account: 60 minutes, per hire (`hr-hire-to-account-slow.kql`).
- On the log-alert path (no Sentinel) the "alarms" tile reads Azure Monitor alerts through Resource Graph; those carry no true/false-positive label, which the tile says.

## Consequences

**Positive**
- The monthly CISO numbers (`iam-operating-model.md`, section 4) become a link, and a breach pages the team.

**Negative, said plainly**
- **The hire clock starts when AD gets the account**, not when HR saved the record: the logs do not hold that moment. ServiceNow's audit trail does.
- Snapshot KPIs are as fresh as the last `08-Measure-KPIs.ps1` run; the alarm reports a snapshot older than 2 days as "not measured".
- Each log search alert bills monthly (15-minute rule $0.50 a month in eastus2).

## How it is measured

| Measure | Source | Target |
|---|---|---|
| Rule cases (offline) | `harness.py check` | 11 cases, positive and negative per rule. 2026-12-05: OK |
| Workbook renders all six tiles with data | C06 step 6 | fill after running |
| A snapshot with 3 standing admins raises a High alert by email | C06 step 8 | fill after running |
| Time from breach to email | C06 step 8 | fill after running |

## Revisit trigger

- The lab buys Power BI or Fabric: publish the same queries there.
- A KPI target changes in the operating model: change the `.kql` in the same pull request.

## Evidence

- `lab/terraform/modules/identity-kpi-monitoring/`, `lab/monitoring/workbooks/identity-kpis/`, `lab/scripts/kpi/`
- `lab/kql/hr-hire-to-account-slow.kql`, `lab/kql/identity-kpi-off-target.kql`, their cases in `lab/monitoring/kusto-harness/cases/`, and the `IdentityKpi_CL` entry in `schemas.json`
- Runbook `demo/walkdown/backlog/C06-seeing-the-identity-system-work.md`

## Sources (read 2026-12-05)

- Azure retail prices API, eastus2, 2026-12-05: log alerts per rule per month $0.50 (15-minute), $1.00 (10-minute), $1.50 (5-minute), $3.00 (1-minute); Log Analytics Analytics Logs ingestion $2.76 per GB.
- `lab/docs/standards/iam-operating-model.md` sections 3 and 4 (targets and audiences).
- verify: the workbook JSON schema fields (`Notebook/1.0`, `KqlItem/1.0`, `queryType` 1 for Resource Graph) against a workbook exported from the portal on the day.
