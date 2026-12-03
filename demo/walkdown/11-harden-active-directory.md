# 11. Harden Active Directory

Day 10 · 1 h 30 min · cost: DC01 running

## Ticket (open it first)

- **Summary:** Ch11: admin tiers, Protected Users and Windows LAPS on DC01, scanned before and after
- **Priority:** Medium
- **Request:** Keep top admins off lower-tier computers. Apply the tier model and LAPS on DC01, and prove it with a scan before and after and one refused sign-in.
- **Done when:** `Test-AdHardening.ps1` shows the "after" state, and a Tier-0 admin is refused on a lower tier.

## Must already exist

Chapter 2. DC01 started. An owner-opened operator session [PC, WSL] (Run Command on a DC is a Tier-0 action).

## Steps

1. [PC, WSL] `lab/scripts/dc/hardening/Test-AdHardening.ps1` through `run-on-dc.py`. → The "before" findings. **LIVE**
2. [PC, WSL] `Set-AdTiering.ps1`, then `Enable-WindowsLaps.ps1`, through `run-on-dc.py`: [`lab/scripts/dc/hardening/README.md`](../../lab/scripts/dc/hardening/README.md), "Run it". **LIVE (no camera; show the output)**
3. [PC, WSL] `Test-AdHardening.ps1` again. → The "after" state. **LIVE**
4. [PC] Show the refused sign-in from the README, "The sign-in proof". → **RECORD:** [`lab/evidence/ad-hardening/20261107T0057Z/`](../../lab/evidence/ad-hardening/20261107T0057Z/) if the live proof does not run.
5. [PC] Azure portal > Monitor > Alerts. → The Run Command alert `ala-vm-dc01-runcommand-*` fired for each script. **LIVE**

## Say this (in your own words)

- DC01 has no public IP and no RDP or LDAPS from the internet: people come in through Bastion, scripts through Run Command, which raises an alert. (ADR 0013)
- In the first run the PingCastle risk score went from 58 before to 50 after, and the verify script with the sign-in proof gave 35 PASS, 0 FAIL. (evidence `ad-hardening/20261107T0057Z`, files 00, 07, 08)
- Both scripts stopped on their first live apply (a wildcard bug, then a schema-cache read-back) and were fixed before the full apply. The failed logs are kept. (evidence `ad-hardening/20261107T0057Z`, files 02, 05)

## If it goes wrong

- Run Command times out: DC01 is deallocated. Start it; wait for the agent.
- A service breaks after tiering: read "Why the old admins stay out of Protected Users" in the hardening README.

## Undo

The scripts are not reversed in the lab. DC01 is deleted on Day 11.
