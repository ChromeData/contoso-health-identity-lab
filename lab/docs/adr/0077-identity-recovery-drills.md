# ADR 0077: Recovering identity after a disaster (three drills)

- **Status:** BUILT. `lab/scripts/powershell/dr/Invoke-EntraRestoreDrill.ps1` (Pester for its guards), `lab/scripts/dc/dr/Invoke-AdRecycleBinDrill.ps1` (ASCII and dry-run checks), `lab/kql/entra-hard-delete.kql` (harness cases, emulator only). The CA drill reuses the existing `Invoke-CaRestoreDrill.ps1` and the pipeline. Never run. Backlog chapter D08.
- **Date:** 2026-12-05 (amended 2026-12-05 after review 2: see the amendment below)
- **Scope:** Contoso Health lab scenario. Not a real employer.

## Context

Identity is the first system every other system needs after an incident.
Three failure types are common: someone deletes objects in Entra; someone
weakens a Conditional Access policy in the portal; someone deletes objects
in AD. A forest-wide compromise is the fourth and worst.

Learn ("Recover from deletions in Microsoft Entra ID", updated 2026-06-15):
users, Microsoft 365 groups, cloud security groups, app registrations,
service principals, administrative units, Conditional Access policies and
named locations are soft deleted and restorable for 30 days; a user keeps
"ObjectID, group memberships, roles, licenses, and application
assignments". "All other item types are hard deleted and can't be
restored ... Your administrators and Microsoft can't restore hard-deleted
items." A restored named location comes back NOT trusted. Microsoft
recommends restoring a CA policy in report-only first.

## Options considered

1. **Three small drills with timings, one alarm for the unrecoverable case
   (chosen).**
2. **A backup product (Microsoft Entra Backup and Recovery, preview; or a
   third party).** verify: availability in the trial tenant. The drills
   work without it.
3. **Only describe recovery.** Not proof.

## Decision

1. **Entra soft delete.** `Invoke-EntraRestoreDrill.ps1 -Apply` makes a
   drill user, group (user as member) and app, deletes them, restores them
   from deleted items, proves same ids and the membership, then deletes and
   purges them. Timed. It touches only objects named `drill-*-<stamp>` of
   its own run.
2. **CA from code.** The pipeline is the backup. The owner changes CA001 in
   the portal (a mistaken edit: an exclusion added), the nightly drift
   check (ADR 0021) or a plan shows the drift, and an apply from `main` puts
   it back. The same day: delete a report-only test policy and restore it
   from "Deleted policies" in report-only, the Microsoft-documented path.
   `Invoke-CaRestoreDrill.ps1` covers the Graph-managed policies.
3. **AD object restore.** `Invoke-AdRecycleBinDrill.ps1` on DC01: Recycle
   Bin on (one-way; a separate key), delete a drill user in a drill group,
   `Restore-ADObject`, prove the membership came back. Objects live in
   `CN=Users`, outside the Cloud Sync scope.
4. **Alarm.** `entra-hard-delete.kql`: any "Hard delete" (the 30-day window
   removed) is High; one actor with 10 or more deletes in 15 minutes is a
   bulk delete (High if a CA policy is in it).

## What each drill proves, and what it does not

| Drill | Proves | Does not prove |
|---|---|---|
| Entra soft delete | the 30-day restore works, with ids and memberships | anything about hard-deleted objects (none can be restored) |
| CA from code | the repository restores policy, faster than memory | a policy that was never in code |
| AD Recycle Bin | one object and its links come back on a live DC | authoritative restore, a lost DC, or a compromised forest |

**What a real forest recovery needs that the lab cannot show:** a
system-state backup of one DC per domain taken before the incident and kept
offline; an isolated network to restore into; seizing the FSMO roles;
raising the RID pool; resetting the krbtgt password twice and every Tier-0
password; metadata clean-up of every other DC; then rebuilding the rest
from clean media (Microsoft, "AD Forest Recovery Guide"). The lab has one
DC and no backup. An authoritative restore (DSRM, `ntdsutil`) is explained
on camera, not run.

## Consequences

- **Cost:** Entra and CA drills $0. The AD drill needs DC01 running (RUN-PLAN DC days).
- **The Recycle Bin cannot be turned off again.** Accepted: it is
  Microsoft's recommended state.
- **The Entra drill's purge raises the alarm.** On purpose: the drill also
  tests the rule.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| Entra drill: all steps PASS, seconds per restore | the drill JSON | fill after running |
| CA drift found and reverted by apply | drift issue, apply log | fill after running |
| AD drill: restore seconds, membership back | DC01 output | fill after running |
| Hard-delete alert fires for the purge | Sentinel / Log Analytics | fill after running |

## Amendment 2026-12-05: drill 2 is core chapter 35 (review 2)

Drill 2's first half (change CA001 by hand, see the drift, let the next
apply put it back) is the same test as core chapter 35 ("one red run that
names CA001"). D08 now points there for it and keeps only what chapter 35
does not do: restore a DELETED Conditional Access policy from the portal's
deleted-policies list. The drill count stays three: Entra objects, a
deleted CA policy, an AD object.

## Revisit trigger

- A second DC or a system-state backup exists: add an authoritative restore drill.

## Evidence

- `lab/scripts/powershell/dr/Invoke-EntraRestoreDrill.ps1`
- `lab/scripts/dc/dr/Invoke-AdRecycleBinDrill.ps1`
- `lab/kql/entra-hard-delete.kql`, `lab/monitoring/kusto-harness/cases/entra-hard-delete.json`
- Existing: `lab/scripts/powershell/Invoke-CaRestoreDrill.ps1`, ADR 0021
- Runbook: `demo/walkdown/backlog/D08-recovering-identity-after-a-disaster.md`

## Sources (read 2026-12-05)

- https://learn.microsoft.com/en-us/entra/architecture/recover-from-deletions
- https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/get-started/adac/active-directory-recycle-bin (verify: "can't be disabled" wording on the day)
- https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-guide (verify on the day)
