# 1. HR hires an employee

Day 3 · 45 min · cost: DC01 running (about $0.17 an hour)

## Ticket (open it first)

- **Summary:** Ch01: hire Sam Rivera in HR with no IT ticket
- **Priority:** Highest
- **Request:** HR hires Sam Rivera, cloud engineer, start date today. IT does nothing by hand: the account must come from the HR record.
- **Done when:** The Entra provisioning log shows Sam created from HR, with no password typed by a person.

## Must already exist

DC01 built and Cloud Sync running (chapter 2 steps 1 to 3). The HR provisioning app (`lab/scripts/mock-hr/New-InboundProvisioningApp.ps1`, run once on Day 3 [PC, WSL]). HR source: ServiceNow HR if `feat/servicenow-hr-source` is merged (task B4), else OrangeHRM in WSL (`lab/hris/orangehrm/hris.sh`).

## Steps

1. [PC] Open the HR system. Add Sam Rivera: job title Cloud Engineer, department IT, manager, start date today. → The form has no password field. **LIVE**
2. [PC] Wait for the connector (it polls every minute) (OrangeHRM: [`lab/hris/README.md`](../../lab/hris/README.md), "Start it"). → The connector log shows one hire sent. **LIVE**
3. [PC] GitHub > Actions > `hr-feed`. → A run that says "hired, Sam Rivera". **LIVE**
4. [PC] Entra admin center > Identity > Applications > Enterprise applications > the HR inbound provisioning app > Provisioning logs. → Sam: Create, Success. **LIVE**
5. [PC] Identity > Users > search "Sam". → Sam exists. Source: Windows Server AD (after the next Cloud Sync cycle). **LIVE**

## Say this (in your own words)

- HR is the source of truth. A hire goes through Entra API-driven inbound provisioning to on-site AD, as the HR-SYNC identity, with no stored secret. (ADR 0006, ADR 0028)
- The first HR system was OrangeHRM, self-hosted at $0, polled every minute through one least-data database view. (ADR 0028)
- The joiner Lifecycle Workflow ran on a schedule every 3 hours in the first run. (E91)

## If it goes wrong

- No `hr-feed` run: the connector did not see the row. Check its log, then the view or the ServiceNow table.
- Provisioning log says "quarantine": the agent on DC01 was offline. Start DC01, then run [`lab/scripts/demo/preflight.sh`](../../lab/scripts/demo/preflight.sh) [PC, WSL]. (field note 4)
- The feed run stops "cannot read run history": that is the fail-closed rule, not a bug. Re-run it. (field note 9)

## Undo

Terminate Sam in HR (that is chapter 6), or [PC, WSL] `lab/scripts/dc/Remove-DemoHire.ps1` through `run-on-dc.py`.
