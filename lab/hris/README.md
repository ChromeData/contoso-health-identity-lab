# The HR system: ServiceNow HR Service Delivery, and its connector to Entra

Contoso Health's HR team works in **ServiceNow HR Service Delivery** (HR
Core), on a ServiceNow personal developer instance. It stands in for the
hospital's Workday. A small **connector** carries each HR change to
Microsoft Entra **API-driven inbound provisioning**, which writes the worker
into Active Directory. Cloud Sync, group rules, AWS and ServiceNow
(as an app) follow. Why ServiceNow HR and why this shape:
[ADR 0038](../docs/adr/0038-servicenow-hr-service-delivery-as-the-hr-system.md)
(it replaces OrangeHRM, [ADR 0028](../docs/adr/0028-orangehrm-as-the-hris.md),
which stays as a fallback source).

```
HR saves the HR profile and the primary Job in ServiceNow HR
  -> connector (every 60 s) reads one view as svc.hr-feed: 8 HR fields per worker
  -> one commit to lab/scripts/mock-hr/hr_feed.csv on hr-feed (the outbox)
  -> hr-feed.yml signs in as HR-SYNC (GitHub OIDC, no secret)
  -> Entra bulkUpload -> provisioning agent -> AD (DC01) -> Cloud Sync -> Entra
  -> dynamic groups, access packages, AWS (SCIM), ServiceNow (as an app)
```

## Start it (once per session)

1. Wake the instance: sign in at developer.servicenow.com (the owner's
   login). A developer instance sleeps when idle and is reclaimed after
   some days without use.
2. Run the connector:

```powershell
cd lab/hris/connector
node sync.mjs --dry-run                     # must print "No change in ServiceNow HR"
node sync.mjs --watch 60                    # the connector, every 60 seconds
```

The connector's password is in Windows Credential Manager
(`contoso-lab-servicenow-hrfeed-dev467702`, account `svc.hr-feed`; on a Mac,
the Keychain item with the same name). Nothing prints it.

**First time, or a new instance:** put the instance's admin password in
Credential Manager (`contoso-lab-servicenow-admin-<instance>`, account
`admin`), set `SN_HR_INSTANCE=https://<instance>.service-now.com` if it is
not `dev467702`, then:

```powershell
$env:PLAYWRIGHT_FROM = "$HOME\labs\contoso-health-identity-lab\lab\setup\signup-assist"   # in a worktree
node lab/hris/servicenow/setup.mjs --dry-run   # what it would make
node lab/hris/servicenow/setup.mjs             # make it; a second run says "No change"
node --test lab/hris/connector/tests/servicenow-live.test.mjs   # both sides of the access
```

`setup.mjs` needs the HR Core plugin (`com.sn_hr_core`) active. It works in
a hidden browser (no window). It writes `servicenow/setup-record.json`.

## What HR does

All in ServiceNow, signed in as an HR administrator (HR Agent Workspace,
or the HR profile form). The records below were tested through the API
(`hr-actions.mjs`); the clicks in the screens are NOT rehearsed yet. Do
them once before a recording.

**Hire** (the clip's Sam Rivera, 400104, is loaded as a pre-hire: an HR
profile with the employee number and no job)

1. The HR profile: **Employment start date**. Save.
2. **Jobs** related list > New: **Primary** ticked, **Department**,
   **Business title**, **Manager**, Job start date. Save.

The connector sends the hire once all of these are saved. Before that it
prints "HELD ... the HR profile is not finished" or "no manager on the
primary Job yet": a hire goes out once, complete.

**Job change:** the primary Job > a new Department or Business title >
Save.

**Leaver:** the HR profile > **Employment end date** > Save (and the
Job's end date). A date today or earlier is sent at the next sync. A later
date waits until that day. Clearing the date brings the worker back.

There is no password anywhere in these screens. Entra's provisioning
service sets the AD account's first password itself.

## Retake reset (after a demo hire)

1. `node lab/hris/servicenow/hr-actions.mjs reset --id 400104` makes Sam a
   pre-hire again (no Job, no dates).
2. `lab/scripts/demo/reset-demo-hire.sh 400104 --apply` as the operator
   removes the row on `hr-feed` and the AD account (lab/scripts/demo/README.md).
   Do step 1 first: if the row leaves `hr-feed` while ServiceNow HR still
   has the job, the connector sends the worker again as a new hire.

## Rehearse without a person

`servicenow/hr-actions.mjs` saves the same records as HR (as the admin) and
prints the UTC time of the save that finishes the task:

```powershell
node lab/hris/servicenow/hr-actions.mjs hire  --id 400104 --job "Cloud Engineer" --dept "Information Technology" --manager 400100
node lab/hris/servicenow/hr-actions.mjs move  --id 400104 --job "IAM Engineer"
node lab/hris/servicenow/hr-actions.mjs leave --id 400104 --date 2026-12-02
node lab/hris/servicenow/hr-actions.mjs reset --id 400104
node lab/hris/connector/sync.mjs --store file:<a copy of hr_feed.csv>   # sends nothing
```

## What the connector can read

Only the view `u_contoso_worker_feed`: employee number, first and last
name, department, business title, the manager's employee number,
employment start and end date. A birthday, a salary, the HR tables, the
user table and every other table are refused. The live test proves both
sides; how it is enforced is in ADR 0038, decision 2.

## The fallback source: OrangeHRM

The OrangeHRM files stay (`orangehrm/`, ADR 0028). To use it on the Mac:
`orangehrm/hris.sh up`, then `node sync.mjs --source orangehrm --watch 60`
(or `HR_SOURCE=orangehrm`). The rules, the outbox and the send are the same.
OrangeHRM's screens: PIM > Add Employee, Job, Report-to, Terminate
Employment; its rehearsal driver is `orangehrm/hr-clicks.mjs`.

## Measured times

Each time names its run (rows in `lab/evidence/capture-log.csv`). The start
point is not the same in each run: read the "from" column before you compare.

| Run | Date | What | From | AD | Entra | ServiceNow | AWS | Other |
|---|---|---|---|---|---|---|---|---|
| E52 | 2026-10-28 | Leaver, hand-edited CSV (no HR system yet) | provisioning send 23:41:26Z | +0:07 | +2:47 | not recorded | +8:57 | |
| E122 | 2026-11-07 | Leaver, the Contoso HR form | HR click 01:26:04Z | +7:10 (after a re-run: the agent was offline) | +7:56 | +11:06 | +29:17 | |
| E174 | 2026-11-07 | Hire, OrangeHRM | last HR click 17:50:37Z | +1:31 | +16:36 | +26:46 | +45:51 | |
| E175 | 2026-11-07 | Job change, OrangeHRM | HR save 18:20:15Z | +0:45 | +2:15 | | | ICU package +34:55 |
| E176 | 2026-11-07 | Leaver, OrangeHRM | HR save 18:37:19Z | +0:39 | +10:37 | +20:05 | +39:10 | |
| E180 | 2026-11-07 | Leaver, leave-date workflow | HR click 23:45:56Z | +1:04 | +6:41 | | | scheduled leaver ran +1:24:38 |
| E187 | 2026-11-10 | Leaver, with the Logic App | the re-sent run 01:52:30Z | +1:03 | on demand | | | automatic package removed +12:43 |

The clips use E174 (hire), E175 (job change) and E176 (leaver). "7 seconds"
and "less than 3 minutes" are E52: they start at the provisioning send of a
hand-edited file, not at an HR click.

## What the leaver does, in order, and what it does not do

With no hand step (HR's end date, then the automation):

1. HR saves the end date. Within a minute the connector sends one fact, not
   active. AD disables the account and moves it to `OU=Disabled` (E176: 39 s).
2. Entra disables the account at the next Cloud Sync cycle (E176: 10 min 37 s).
   Dynamic groups drop the user. An automatic package goes into its 72-hour
   grace period; it is not removed yet.
3. ServiceNow and AWS disable the user at their next SCIM cycle (E176: 20 min
   and 39 min). AWS sessions and role credentials that were already issued
   stay valid until they expire (AWS behaviour; not tested in the lab).
4. At the next scheduled run of the leave-date leaver workflow (every hour in
   the lab tenant, E179; Entra's default is 3 hours): refresh tokens revoked,
   pending requests cancelled, requested packages removed, the Logic App
   removes the automatic packages (E187), groups and licences removed. So
   sign-in sessions are revoked last, not first (E180: 1 h 24 min after HR).
5. Not done by any automated step:
   - the person's `adm-` admin account (`lab/iga/admin-accounts.json`). It
     stays enabled with its PIM eligibility, so it can still activate a role.
     Compensating control today: the quarterly review of privileged access
     (ADR 0012, T1), and the PIM activation alarm (chapter 16);
   - AD group memberships: `lab/scripts/dc/Clear-LeaverAdGroups.ps1` is built
     and tested offline, but it never ran and no leaver step calls it;
   - non-human identities the person owns: `04-Leaver.ps1` reports them, by
     hand.

The manual path contains first: `lab/scripts/powershell/04-Leaver.ps1`
revokes sessions even while the disable is still pending, then removes
packages, groups and app accounts. It is the urgent-leaver path, and an
operator runs it.

## Files

| File | What it does |
|---|---|
| `servicenow/setup.mjs` | Prepares the instance as code (idempotent): the roster, the view, the role, the ACLs, the job data filter attribute, the integration user and its password |
| `servicenow/lib/view.mjs` | The one view the connector may read (8 HR fields + join keys) |
| `servicenow/lib/roster.mjs` | The go-live load from `hr_feed.csv` + `clip-characters.json` |
| `servicenow/lib/admin-session.mjs` | The admin's hidden-browser session (setup only; REST basic auth as admin is refused) |
| `servicenow/clip-characters.json` | People the clips hire on camera, loaded as pre-hires |
| `servicenow/hr-actions.mjs` | Rehearsal driver: hire, move, leave, reset |
| `servicenow/setup-record.json` | Every record the load owns, with its sys_id (no secret) |
| `connector/sync.mjs` | The connector (once, `--dry-run`, `--watch 60`, `--source servicenow\|orangehrm`) |
| `connector/lib/sources.mjs` | The switch between the HR sources |
| `connector/lib/servicenow.mjs` | Reads the view as `svc.hr-feed` (password from Credential Manager or the Keychain) |
| `connector/lib/feed.mjs` | Pure rules: hired, moved, left, came back, held |
| `connector/lib/store.mjs` | The outbox on `hr-feed` through `gh`, run as the lab bot via `lab/scripts/operator/github-bot/bot-gh` (1-hour App token for this repo, no personal login, no fallback), sha-checked writes, and each send's result |
| `connector/lib/hris.mjs` | OrangeHRM: reads its view as `hr_connector` |
| `connector/tests/connector.test.mjs` | `node --test`: rules, store (fake `gh`), OrangeHRM seed and view |
| `connector/tests/servicenow.test.mjs` | `node --test`: the view, the mapping, the same feed as OrangeHRM for each HR change (recorded fixture) |
| `connector/tests/servicenow-live.test.mjs` | Live, read-only: allowed and refused reads as `svc.hr-feed`; skips with no secret or no instance |
| `orangehrm/` | The fallback HR system (ADR 0028): compose, Dockerfile, `hris.sh`, seed, view, `hr-clicks.mjs` |
