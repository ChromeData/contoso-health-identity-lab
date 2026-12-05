# D08. Recovering identity after a disaster

Backlog · 2 h 30 min · cost: DC01 running for drill 3 · needs DC01 for drill 3

## Ticket (open it first)

- **Summary:** D08: restore drills for Entra objects, a Conditional Access policy, and an AD object
- **Priority:** High
- **Request:** Prove we can put identity back: a deleted user, group and app in Entra; a deleted Conditional Access policy; a deleted AD user with its groups. Time each one. (A wrong CA change put back from code is core chapter 35.)
- **Done when:** Three drill results with times, and the hard-delete alert seen.

## Must already exist

Chapter 7 (CA in code), chapter 16 (alerts), chapter 19 (PR flow), DC01 running for drill 3. Load `lab/kql/entra-hard-delete.kql` as a query.

## Steps

1. [PC] Drill 1: `Connect-MgGraph -Scopes User.ReadWrite.All,Group.ReadWrite.All,Application.ReadWrite.All,Directory.ReadWrite.All`. `Invoke-EntraRestoreDrill.ps1` (report), then `-Apply`. → PASS for every step, seconds per restore, a JSON file. **LIVE**
2. [PC] Run the hard-delete query. → A High row for the drill's purge. **LIVE**
3. [PC] Drill 2: a wrong change to CA001, put back from code, is [core chapter 35](../35-the-tenants-settings-as-tests.md): say so and do not repeat it. Here: make a report-only test policy, note the clock, delete it, then Conditional Access > Deleted policies > Restore > Report-only. → The policy is back, report-only; note the minutes. **LIVE**
4. [PC, WSL] Drill 3: `run-on-dc.py lab/scripts/dc/dr/Invoke-AdRecycleBinDrill.ps1` (report). If the Recycle Bin is OFF, add `--param Apply=yes --param EnableRecycleBin=yes`; else `--param Apply=yes`. → PASS lines, restore seconds, "group membership came back". **LIVE**
5. [PC] Explain, do not run: authoritative restore (DSRM, `ntdsutil`), and what a forest recovery needs (ADR 0077 table). **LIVE**

## Say this (in your own words)

- Users, groups, apps, CA policies and named locations come back for 30 days; a hard delete cannot be undone by anyone, so I alert on it. (Learn, "Recover from deletions in Microsoft Entra ID", read 2026-12-05)
- For Conditional Access the repository is the backup: the next apply puts a changed policy back (chapter 35); a deleted one also comes back from the portal for 30 days. (ADR 0021, ADR 0077)
- The AD Recycle Bin restores an object with its group links on a live DC; it is not a forest recovery. (ADR 0077)

## If it goes wrong

- Drill 1 "not in deleted items": deleted items are eventually consistent. Wait 30 seconds and run again.
- Drill 2 shows no "Deleted policies" entry: deleted items take a minute to appear. Refresh; the 30-day window starts at the delete.
- Drill 3 "Recycle Bin is off": that is the second key; read the header first (one-way).

## Undo

Drill 1 and 3 clean up after themselves. Drill 2: delete the restored test policy. Stop DC01.
