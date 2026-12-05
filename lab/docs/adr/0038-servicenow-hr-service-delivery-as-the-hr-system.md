# ADR 0038: ServiceNow HR Service Delivery is the lab's HR system; the connector reads one least-privilege view as a machine identity

- **Status:** RAN · ServiceNow (2026-12-03, capture log L11): the instance setup, the two-sided access test, and a hire, a job change and a leaver from ServiceNow HR to the feed ran against the personal developer instance `dev467702`. The Entra side is NOT run with this source: the tenant trials ended on 2026-11-26. From the feed on, the path is the one ADR 0028 measured in the tenant (E174-E177), unchanged. Run it again when the owner restarts the lab.
- **Date:** 2026-12-03
- **Risk owner:** Identity platform owner (in the lab, the repository maintainer)
- **Next review:** when the owner restarts the lab (the first live hire), or 2027-03-03
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.
- **Supersedes:** [ADR 0028](0028-orangehrm-as-the-hris.md) decision 1 (OrangeHRM as the HR system). ADR 0028 decisions 2 and 3 stand: the target is on-premises AD through Entra API-driven inbound provisioning, and a scheduled connector reads one view and sends through the `hr-feed` outbox as HR-SYNC. OrangeHRM stays in the repo as a fallback source (`sync.mjs --source orangehrm`).

## Context

A hospital's HR system is an enterprise HR product that also runs its HR
cases. OrangeHRM is a real HR system, but it is not one a 5,000-user
hospital would run beside ServiceNow.
The owner also does not accept a platform that needs a vendor to approve
an account first.

The hospital's HR system of record in the scenario is **Workday**. The lab
cannot have Workday:

| Option | Real, widely known | Access today, no approval wait | HR records (hire, job, manager, end date) | Verdict |
|---|---|---|---|---|
| Workday personal developer tenant | Yes | No: open-access beta, approval "depends on availability"; a tenant idle for 7 days is deleted | Not documented for Core HCM | Rejected (approval wait) |
| SAP SuccessFactors trial | Yes | Trial only | No admin or integration access in the trial | Rejected |
| **ServiceNow HR Service Delivery** on a personal developer instance | Yes | Yes: a free instance at once; HR Core activated from the instance itself | Yes: HR profile, primary job (department, business title, manager), employment start and end date | **Chosen** |
| OrangeHRM Open Source (ADR 0028) | Real, not widely known | Yes | Yes | Kept as a fallback source |

**What ServiceNow HR stands in for.** It stands in for Workday HCM as the
system of record. Say this plainly on camera: in a real hospital,
ServiceNow HR Service Delivery is the HR case and service tool, and Workday
feeds it. Here it holds the worker record itself (the HR profile and the
primary job), because the lab cannot have Workday.

**What is different from a real Workday integration.**

| Real Workday + Entra | This lab |
|---|---|
| Entra's gallery app "Workday to on-premises Active Directory user provisioning" PULLS workers from Workday's web services with an integration system user, on Entra's provisioning schedule | A connector PULLS the view from ServiceNow every 60 s and PUSHES changed workers to Entra **API-driven inbound provisioning** (`bulkUpload`), the route [ADR 0006](0006-api-driven-inbound-provisioning-vs-workday-connector.md) chose for sources with no gallery app |
| Scoping filters, attribute mapping and write-back (email, phone) are set in the Entra app | The rules are in `lab/hris/connector/lib/feed.mjs` (hold, mover, leaver, mass-change limit). No write-back |
| Workday business processes (Hire, Change Job, Terminate) with their own approvals | HR saves the HR profile and the primary Job. HR Service Delivery has lifecycle-event cases for this (the `com.sn_hr_lifecycle_events` plugin), not activated here |
| No middle store | The `hr-feed` outbox commit, sent by HR-SYNC over GitHub OIDC (ADR 0028 decision 3) |

The same provisioning service, the same AD target and everything after it
are the real products. Only the source and the push route differ.

## Decision 1: ServiceNow HR Service Delivery is the HR system

`lab/hris/servicenow/setup.mjs` prepares the instance as code. It is
idempotent: the second run printed "No change" (L11). It loads the roster
Entra already holds (`hr_feed.csv`) as the go-live load, as ADR 0028 did
for OrangeHRM: 6 departments, 12 job profiles, 14 users with an HR profile
each, and 13 primary jobs. Sam Rivera (400104), the worker the clips hire,
is a **pre-hire**: a user and an HR profile with the employee number, but
no job and no start date. The connector holds him until HR finishes the
record on camera. `setup-record.json` lists every record the load owns.

HR's screens: the HR profile (Employment start date, Employment end date)
and the primary Job (Department, Business title, Manager).

## Decision 2: the connector reads ONE view, and nothing else

The connector signs in as `svc.hr-feed`, which holds one role,
`contoso_hr_feed_reader`. The controls, each measured on 2026-12-03:

1. **A database view with eight HR fields**, `u_contoso_worker_feed`
   (`lib/view.mjs`): employee number, first and last name, department,
   business title, the manager's employee number, employment start and end
   date. The joins need their key columns in the view (record references
   and the primary-job flag, no HR data). The view uses "Strict View ACL
   Isolation": only the view's own ACLs decide.
2. **Two ACLs** let only `contoso_hr_feed_reader` read the view.
3. **Two Deny-Unless ACLs** keep a holder of that role out of every other
   table: one on `*` and one on `sn_hr_core_profile` (a table with its own
   Deny-Unless rule does not reach the `*` rule). For every other user the
   rule answers true, and the admin role overrides it. Before them, the
   integration user could read `sys_user` (661 users with email), every
   HR profile's employee number and every department.
4. **HR Core's job data filter.** HR Core hides job records "unless user
   has sn_hr_core.manager or sn_hr_core.profile_reader roles". The
   platform applies the filter to the view too, so the connector saw only
   the pre-hire. Both HR roles read far more than eight fields. The
   platform does not let an active, used security attribute change its
   condition, so setup made a new attribute (those two roles OR the
   reader role) and pointed the job filter at it. HR Core's own attribute
   is unchanged. To undo: point the filter back to
   `sn_hr_core__HrHasManagerOrProfileReader`.

The live test proves both sides (`tests/servicenow-live.test.mjs`, 5 of 5):
the view gives the eight fields for every worker; a birthday (through the
view or the HR profile), the salary table (403), the compensation and bank
tables, the tables behind the view, `sys_user`, `incident` and any write
are refused.

**Why not read job data from the user record.** HR Core copies the primary
job to `sys_user` (department, title, manager). But Entra provisioning
into ServiceNow also writes `sys_user`. If the connector read
`sys_user.department`, a job change could go out, then an Entra
provisioning cycle that has not seen it yet could write the old department
back, and the next sync would send a "move" back. So job data is read
from HR's own tables only. Names come from `sys_user` (the HR profile has
no last name); they are the same value at both ends (HR to AD to Entra to
ServiceNow), so they do not move.

## Decision 3: a machine identity with basic auth; the admin is for setup only

On this instance, REST basic auth as `admin` answers 401. The cause is not
the reset-password property: the instance has
`glide.authenticate.multifactor.for_integrations=true`, and REST basic
auth passes only for a user whose **identity type is Machine**. Measured
on `svc.hr-feed`, one flag at a time: Machine 200, Human 401; the
"internal integration user" and "web service access only" flags do not
change it. The admin is "unclassified", so it gets 401. The admin
password is NOT changed (the owner reads it in the developer portal).

- `svc.hr-feed`: identity type Machine, web services only (no UI sign-in),
  one role. Its 32-character password is made by `setup.mjs`, set on the
  instance and kept only in Windows Credential Manager
  (`contoso-lab-servicenow-hrfeed-dev467702`). A run checks it with one
  REST call and makes a new one only when the call fails or on `--rotate`.
- Setup writes as the admin through a hidden-browser UI session
  (`lib/admin-session.mjs`): the same Table API, called with the session's
  token. ACL and security-attribute writes elevate to `security_admin`
  first, as the UI does; records that belong to HR Core are written from
  the HR Core application (the UI's application picker).

**Production shape (DESIGNED).** An OAuth client-credentials client for
the machine identity instead of a password, or no stored ServiceNow
credential at all: the native Workday app in Entra.

## Decision 4: one connector, two sources, the same output

`sync.mjs --source servicenow` (the default; `HR_SOURCE`) or
`--source orangehrm`. Only the read and the words in a HELD line differ.
The rules, the outbox, the commit lines, `hr-feed.yml` and the SCIM
payload are the same. `tests/servicenow.test.mjs` proves it: for a hire,
a job change, a leaver (today and in the future), a rehire and the
mass-change limit, a ServiceNow change and the same OrangeHRM change give
the same feed bytes and the same commit line. The sender builds each SCIM
payload from the feed row alone, so the payloads are the same.

The rules kept, in ServiceNow words: a hire goes out once the primary Job
(department, business title) and its manager are saved and the HR profile
has its start date; a new department or business title is a mover; an
Employment end date today or earlier is a leaver, a later one waits for
its day; clearing the end date brings the worker back; more than 10
leavers or movers in one sync writes nothing. A profile with two active
primary jobs is held. A 5xx on a read is tried again up to five times;
anything else fails closed.

## Measured (2026-12-03, ServiceNow only)

| UTC | Step (HR's save by `hr-actions.mjs`, then one sync) | Connector |
|---|---|---|
| 04:14:35 | Go-live | No change (14 read, 1 held: the pre-hire) |
| 04:14:51 | Primary Job saved, no manager | HELD: no manager on the primary Job yet |
| 04:15:04 | Manager saved | SEND hire Sam Rivera, Cloud Engineer (Information Technology) |
| 04:15:04 | Next sync | No change (sent once) |
| 04:15:24 | Business title changed | SEND Sam Rivera moves from Cloud Engineer to IAM Engineer |
| 04:20:36 | Employment end date today | SEND Sam Rivera leaves; the sender's `-WhatIf` payload has `active: false` |

Evidence: [`lab/evidence/servicenow-hr/20261203T042036Z/`](../../evidence/servicenow-hr/20261203T042036Z/README.md).

## Consequences

**Positive**
- The HR system is an enterprise product that hospitals run, with no
  approval wait and no cost.
- Least data is enforced by ServiceNow (view, ACLs, confinement), and a
  live test proves both sides.
- The Entra side, the outbox and HR-SYNC do not change.

**Risks and limits**

| Risk or limit | Control or note |
|---|---|
| A developer instance sleeps when idle and is reclaimed after some days without use | Use it at least every few days. If reclaimed: a new instance, `SN_HR_INSTANCE`, its admin password in Credential Manager, then `setup.mjs` (it builds everything again, as code). The live test skips when the instance does not answer |
| The instance's load balancer answered about 4 in 10 requests with an instant 500, and was down for minutes at a time (field notes, 12) | Reads are tried again; setup is re-run (each "ensure" finds what a write that landed made) |
| The job data filter now points to a lab attribute; an HR Core upgrade may skip or overwrite that record | `setup.mjs` checks the filter and fixes it; the live test fails if the view loses its job data |
| The `*` Deny-Unless ACL runs a short script on reads | It returns at once for any user without the role. Remove it with the role if the connector is removed |
| `X-Total-Count` on a refused table still shows how many records exist | No record or field is returned. Counts only |
| A password, not a certificate or OAuth client | Credential Manager only; one role; reads one view; Machine identity cannot sign in to the UI |
| Every user with a role also inherits `snc_required_script_writer_permission` (the platform adds it) | Its own description: it "does not grant write access" on its own. The live test shows no write |
| The clips still show OrangeHRM | They are recorded again when the owner runs the lab (`demo/` is not changed by this ADR) |
| (Added 2026-12-05) The connector writes the outbox as the lab bot (a GitHub App), the same identity that pushes, opens and merges every Terraform PR (`lab/pipelines/docs/3-why-a-public-repo.md`). The host that polls HR therefore holds the most powerful automation key in the repo, and the ServiceNow reader's password | The owner's approval still gates every apply, and the `hr-feed` ruleset limits who may push there. Open: a separate GitHub App for the connector, with write to `hr-feed` only and no PR or merge rights (owner decision). "No stored secret" is true for the HR-SYNC send to Entra only |
| (Added 2026-12-05) The same instance (`dev467702`) is the HR system of record and an app that Entra provisions into (ServiceNow SSO, SCIM, the service desk and fulfilment). Entra provisioning matches on `user_name`, which `setup.mjs` sets to the same value for the roster and the pre-hires; a leaver's SCIM `active=false` deactivates that same `sys_user` record, which HR also uses | Not tested with Entra provisioning on this instance (the first run used a separate instance, `dev459905`, E170). ServiceNow admins and the fulfilment integration sit in the HR system of record. Production keeps HR and the service desk on separate instances |

## Revisit trigger

- The owner restarts the lab: run a hire, a job change and a leaver from
  ServiceNow through to AD and Entra, and add the timings here.
- A Workday tenant with no approval wait becomes available: compare with
  Entra's native Workday app.
- ServiceNow adds an outbound event that can reach GitHub without a stored
  GitHub credential: replace the poll.

## Evidence

- `lab/hris/servicenow/` (setup, view, roster, rehearsal driver, `setup-record.json`)
- `lab/hris/connector/lib/servicenow.mjs`, `lib/sources.mjs`, `tests/servicenow.test.mjs`, `tests/servicenow-live.test.mjs`
- Capture log L11; [`lab/evidence/servicenow-hr/20261203T042036Z/`](../../evidence/servicenow-hr/20261203T042036Z/README.md)
- Microsoft: [API-driven inbound provisioning](https://learn.microsoft.com/entra/identity/app-provisioning/inbound-provisioning-api-concepts), [Workday to on-premises AD provisioning](https://learn.microsoft.com/entra/identity/saas-apps/workday-inbound-tutorial)
- ServiceNow: [developer program (personal developer instances)](https://developer.servicenow.com/)
