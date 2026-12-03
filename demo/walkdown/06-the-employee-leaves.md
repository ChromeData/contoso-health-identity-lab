# 6. The employee leaves

Day 7 · 1 h 30 min · cost: DC01 running; Logic App runs cost cents

## Ticket (open it first)

- **Summary:** Ch06: terminate Sam Rivera in HR; AD, Entra, ServiceNow and AWS disable him
- **Priority:** Highest
- **Request:** HR ends Sam's job today. Every system must disable him with no ticket, and his automatic packages must go.
- **Done when:** AD, Entra, ServiceNow and AWS each show Sam disabled, with the times written in the ticket.

## Must already exist

Chapters 1 to 5. The leaver Logic App: PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-06-leaver`, `enable_lcw_leaver_extension = true` (keep `leaver_role_assignment_import_id = ""`). Then [Mac or PC] `post-apply/New-LifecycleWorkflows.ps1 -IncludeLeaveDateLeaver -LeaverExtensionLogicAppName <output> -UpdateExisting`.

## Steps

1. [Mac] `lab/scripts/demo/preflight.sh`. → READY. **LIVE (no camera)**
2. [PC] HR system: Sam Rivera > Terminate, date today. Note the time. **LIVE**
3. [PC] GitHub > Actions > `hr-feed`. → One leaver sent. **LIVE**
4. [PC] Entra > Users > Sam. → Account enabled: No. Then the provisioning logs of the AWS and ServiceNow apps: Disable, Success. **LIVE**
5. [PC] Entra > Identity Governance > Lifecycle workflows > the leaver > Workflow history. → The Logic App task ran; Sam's automatic packages are removed. **LIVE**
6. [Mac or PC] `lab/scripts/powershell/04-Leaver.ps1` (verify mode). → A time for each system. **LIVE**

## Say this (in your own words)

- In the first measured leaver, AD disabled the account 7 seconds after the HR push; Entra followed in 2.7 minutes. (E52, field note 10)
- The built-in "remove all access package assignments" task skips automatic packages, which I measured, so a Logic App removes them. (ADR 0029)
- The Logic App needs an app-only Graph write permission, because a catalog-scoped role is not honoured for app-only tokens. (ADR 0037)

## If it goes wrong

- `04-Leaver.ps1` says FAILED for AWS, but AWS shows him disabled: read the provisioning log; the first run had this parsing fault. (field note 3)
- Lifecycle workflow did not run: the scheduled leaver runs on its schedule. Run it on demand for Sam.

## Undo

A leaver is not undone. To re-run the take: re-hire a new test worker (chapter 1); `lab/scripts/demo/reset-demo-hire.sh` [Mac] cleans the demo hire.
