# 6. The employee leaves

Day 7 · 1 h 30 min, plus up to 1 h for the scheduled leaver · cost: DC01 running; Logic App runs cost cents

## Ticket (open it first)

- **Summary:** Ch06: terminate Sam Rivera in HR; AD, Entra, ServiceNow and AWS disable him
- **Priority:** Highest
- **Request:** HR ends Sam's job today. Every system must disable him with no ticket, and his automatic packages must go.
- **Done when:** AD, Entra, ServiceNow and AWS each show Sam disabled, with the times written in the ticket, and the leaver workflow history shows his automatic package removed.

## Must already exist

Chapters 1 to 5 (Sam holds "IT - Cloud Engineering Apps", and his AWS and ServiceNow accounts exist). The leave-date mappings, set by `configure-sync.py cloudsync` (chapter 2 step 3) and `hrapp` (chapter 1, H2). The leaver Logic App: PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-06-leaver`, `enable_lcw_leaver_extension = true` (keep `leaver_role_assignment_import_id = ""`). Then the workflows, as the tenant admin (`Connect-MgGraph` with the scopes in the script header, and `az login`: the script reads the Logic App's trigger URL through Azure):

```powershell
pwsh lab/scripts/powershell/post-apply/New-LifecycleWorkflows.ps1 -WhatIf -IncludeLeaveDateLeaver `
  -LeaverExtensionLogicAppName <terraform output leaver_extension_logic_app_name> `
  -LeaverExtensionSubscriptionId <subscription id> -ScheduleIntervalHours 1
# Read the bodies, then run the same line without -WhatIf.
```

This first run creates the workflows, so it needs no `-UpdateExisting`. On a later run with `-UpdateExisting`, add `-EnableJoinerSchedule` if the joiner schedule is on: without it the script turns the schedule off.

## Steps

1. [PC, WSL] `lab/scripts/demo/preflight.sh`. → READY. **LIVE (no camera)**
2. [PC] ServiceNow HR: Sam Rivera's HR profile > Employment end date today > Save (and the end date of his Job). Note the time. **LIVE**
3. [PC] GitHub > Actions > `hr-feed`. → One run: "Left: Sam Rivera". **LIVE**
4. [PC] Entra > Users > Sam. → Account enabled: No, after the next Cloud Sync cycle. Then the provisioning logs of the ServiceNow and AWS apps: Disable, Success, each at its next SCIM cycle (about 20 and 40 minutes in E176). **LIVE**
5. [PC] Entra > Identity Governance > Lifecycle workflows > "Contoso - Leaver (HR leave date, scheduled)" > Workflow history. It runs at the next schedule run after Entra has Sam's leave date (up to 1 hour). → All tasks ran, the Logic App task too; Sam has no delivered automatic package. **LIVE**
6. [PC] Write the times in the ticket: HR's save (step 2), AD (the HR provisioning log), Entra, ServiceNow and AWS (their provisioning logs), the leaver run (step 5). **LIVE**

## Say this (in your own words)

- In the OrangeHRM test leaver on 2026-11-07, AD disabled the account 39 s after HR's save, Entra 10 min 37 s after it, ServiceNow 20 min, and AWS 39 min. (E176)
- My first measured leaver, on 2026-10-28, ran before there was an HR system: from the provisioning send of a hand-edited file, AD took 7 seconds and Entra less than 3 minutes. (E52)
- The built-in "remove all access package assignments" task skips automatic packages, which I measured, so a Logic App removes them. (E180, ADR 0029)
- The Logic App's identity has a tenant-wide Graph permission. Its read named no access package, and with only a catalog role such a read is refused (E172, E183). I kept the wider permission and limited who can start the Logic App and what it does. (ADR 0037, amendment)
- The automatic leaver does not contain first: sessions are revoked only at the scheduled run, after the disable. It does not touch the person's `adm-` account or AD groups. That list is in [`lab/hris/README.md`](../../lab/hris/README.md), "What the leaver does".

## If it goes wrong

- No `hr-feed` run: the end date is later than today, or the connector is stopped. A later date waits for that day.
- Lifecycle workflow did not run: it runs on the tenant schedule. Run it on demand for Sam (Workflow > Run on demand). That is a hand step: say so on camera.
- The Logic App run shows 403: the Graph permission is missing (ADR 0037). Check the apply of `kan-06-leaver`.
- Urgent leaver, or the automation is down: `pwsh lab/scripts/powershell/04-Leaver.ps1 -UserPrincipalName sam.rivera@contosohealthlab.com` contains first (revoke, then remove packages, groups and app accounts). It changes the tenant: run it with `-WhatIf` first. Without `-UserPrincipalName` it targets Dana Okafor, the first-run leaver.
- `04-Leaver.ps1` says FAILED for AWS, but AWS shows him disabled: read the provisioning log; the first run had this parsing fault. (field note 3)

## Undo

A leaver is not undone. To re-run the take: re-hire a new test worker (chapter 1); `lab/scripts/demo/reset-demo-hire.sh` [PC, WSL] cleans the demo hire.
