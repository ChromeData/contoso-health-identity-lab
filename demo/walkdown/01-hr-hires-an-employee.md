# 1. HR hires an employee

Day 3 · 45 min for the hire, plus about 1 h 30 min for "Before the hire" · cost: DC01 running (about $0.17 an hour)

## Ticket (open it first)

- **Summary:** Ch01: hire Sam Rivera in HR with no IT ticket
- **Priority:** Highest
- **Request:** HR hires Sam Rivera, cloud engineer, start date today. IT does nothing by hand: the account must come from the HR record.
- **Done when:** The Entra provisioning log shows Sam created from HR, with no password typed by a person.

## Must already exist

- DC01 built and Cloud Sync configured (chapter 2 steps 1 to 3). Keep the `parentDistinguishedName` expression that `02-Configure-Domain.ps1` printed in chapter 2 step 2, in a file `parentDN.txt`.
- After H7 below: the governance PR applied (chapter 3 step 1), then the code change of [chapter 19](19-change-access-with-code.md): the package "IT - Cloud Engineering Apps" and its rule for the job title Cloud Engineer. Sam's access in chapter 3 comes from that package, so chapter 19 runs before this hire.
- HR source: ServiceNow HR on `dev467702`, loaded (task B3). Sam Rivera (400104) is in it as a pre-hire: an HR profile with no job yet.

## Before the hire (Day 3, once)

H1. [PC, WSL] `pwsh lab/scripts/mock-hr/New-InboundProvisioningApp.ps1`. → It prints ServicePrincipalId and JobId. Write them in `lab/setup/handback.env` as `HR_PROV_SP_ID` and `HR_PROV_JOB_ID`. **LIVE (no camera)**

H2. [PC, WSL] Connect the HR job to DC01 and set its mappings:

```bash
python3 -I lab/scripts/dc/configure-sync.py hrapp --domain corp.contosohealthlab.com \
  --sp <HR_PROV_SP_ID> --job <HR_PROV_JOB_ID> \
  --default-ou "OU=Workforce,DC=corp,DC=contosohealthlab,DC=com" \
  --parent-dn-file parentDN.txt --mail-domain contosohealthlab.com
```

→ The agent key, the default OU, the OU expression, the hire date, the leave date and the mail mapping are set, and the job starts. Without this step a hire does not reach AD, the leave-date leaver (chapter 6) never starts, and the first-pass email fails (E121). **LIVE (no camera)**

H3. [PC, WSL] HR-SYNC, the identity that sends HR changes: [`lab/scripts/mock-hr/README.md`](../../lab/scripts/mock-hr/README.md), "One-time setup", steps 2 to 6 (bootstrap apply with `enable_hr_sync`, the owner of the provisioning service principal, the consent check, the repository variables, the dry run). The `hr-feed` branch and its ruleset exist from the first run: check them, do not make them again. **LIVE (no camera)**

H4. [PC] HR source live: [`lab/hris/README.md`](../../lab/hris/README.md), "Start it". `node sync.mjs --dry-run` → "No change in ServiceNow HR". Then start `node sync.mjs --watch 60`. **LIVE (no camera)**

H5. [PC] Marcus Bello back to Nursing. ServiceNow HR holds him in ICU, which is where the first run ended. Chapter 5 moves him to ICU, so he must start in Nursing: `node lab/hris/servicenow/hr-actions.mjs move --id 100310 --dept Nursing`. → Within a minute the connector sends one change, and an `hr-feed` run sends Marcus Bello, Registered Nurse (Nursing). **LIVE (no camera)**

H6. [PC, WSL] Load the roster into the new tenant. The connector sends only changes, and the roster is not a change: it was in the outbox before the new tenant existed. So send the 11 workers once, by hand, first as a dry run:

```bash
IDS=100488,100477,200015,200021,100310,300001,200030,400100,400101,400102,400103
gh workflow run hr-feed.yml --ref hr-feed -f dry_run=true  -f employee_ids=$IDS   # read the run: 11 rows
gh workflow run hr-feed.yml --ref hr-feed -f dry_run=false -f employee_ids=$IDS
```

Leave out Dana Okafor (100492) and Priya Nair (100205): they are leavers in the roster, and they left before this tenant existed. → The run sends 11 rows; the provisioning log shows 11 creates. **LIVE (no camera)**

H7. [PC] After the next Cloud Sync cycle (about 20 min): Entra > Identity > Users. → The 11 workers, source Windows Server AD, each with an employee hire date. Sofia Reyes and Grace Mwangi are the nurse and the manager of chapter 4; Marcus Bello (Nursing) is the mover of chapter 5. **LIVE (no camera)**

Now, between H7 and H8: the governance PR (chapter 3 step 1), then [chapter 19](19-change-access-with-code.md). Both applies are green because the workers have a hire date.

H8. [PC] Chapter 3 step 2: `lab/scripts/powershell/post-apply/Invoke-PostApply.ps1 -ListOnly`, then the dry run, then `-Execute`. It runs now and not before, because `Set-AutoAssignmentPolicies.ps1` refuses while no worker has a hire date. → The automatic policies, one for each birthright package, "IT - Cloud Engineering Apps" too. **LIVE (no camera)**

## Steps

1. [PC] ServiceNow HR, signed in as an HR administrator: Sam Rivera's HR profile > Employment start date today > Save. Then Jobs > New: Primary, Department Information Technology, Business title Cloud Engineer, Manager Joan Ferris, Job start date today > Save. → No screen has a password field. **LIVE**
2. [PC] The connector log. → "SEND hire Sam Rivera, Cloud Engineer (Information Technology)" within a minute. Before the job and the manager are saved, it says "HELD". **LIVE**
3. [PC] GitHub > Actions > `hr-feed`. → A run that says "Hired: Sam Rivera". **LIVE**
4. [PC] Entra admin center > Identity > Applications > Enterprise applications > the HR inbound provisioning app > Provisioning logs. → Sam: Create, Success. **LIVE**
5. [PC] Identity > Users > search "Sam". → Sam exists. Source: Windows Server AD (after the next Cloud Sync cycle). **LIVE**
6. [PC] Sam's first credential. Sam is in IT, and the joiner workflow (E91) gives a first pass only to Nursing hires. (This walk-down makes that workflow only in chapter 6, with its schedule off.) So the help desk issues it: as `adm-raj.patel` with PIM-Tier1-Helpdesk active (chapter 9), Entra > Users > Sam Rivera > Authentication methods > Add > Temporary Access Pass, one-time use, 8 hours. Give it to Sam in person ([`help-desk-identity-verification.md`](../../lab/docs/runbooks/help-desk-identity-verification.md)). Never show the value on camera. **LIVE**

## Say this (in your own words)

- HR is the source of truth. A hire goes through Entra API-driven inbound provisioning to on-site AD. The send signs in as HR-SYNC with no stored secret. The connector itself holds two credentials: the ServiceNow reader's password and the lab bot's key, which can also push and merge code (ADR 0038, risks). (ADR 0006, ADR 0038)
- The first HR system was OrangeHRM, self-hosted at $0, polled every minute through one least-data database view. (ADR 0028)
- In the first run, the joiner Lifecycle Workflow ran every 3 hours, for Nursing hires only. It made a one-time pass for a test nurse (E91). Sam is IT, so the help desk issued his pass.

## If it goes wrong

- No `hr-feed` run: the connector did not see the change. Check its log, then the view in ServiceNow HR.
- The connector says "HELD": the job or the manager is not saved yet. Save them.
- Provisioning log says "quarantine": the agent on DC01 was offline. Start DC01, then run [`lab/scripts/demo/preflight.sh`](../../lab/scripts/demo/preflight.sh) [PC, WSL]. (field note 4)
- The feed run stops "cannot read run history": that is the fail-closed rule, not a bug. Re-run it. (field note 9)
- The run stops "One-time setup not finished": step H3 is not complete. The summary names the missing variable.

## Undo

Sam leaves in HR (that is chapter 6). For a re-take: [`lab/hris/README.md`](../../lab/hris/README.md), "Retake reset" (`hr-actions.mjs reset --id 400104`, then `reset-demo-hire.sh 400104 --apply` [PC, WSL]).
