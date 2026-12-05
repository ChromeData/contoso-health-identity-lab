# 11. Harden Active Directory

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Day 10 · 1 h 30 min · cost: DC01 running

## Ticket (open it first)

- **Summary:** Ch11: admin tiers, Protected Users and Windows LAPS on DC01, scanned before and after
- **Priority:** Medium
- **Request:** Keep top admins off lower-tier computers. Apply the tier model and LAPS on DC01, and prove it with a scan before and after and one refused sign-in.
- **Done when:** `Test-AdHardening.ps1` shows the "after" state, and the record of a Tier-0 admin refused on a Tier 2 PC (E142) is shown.

## Must already exist

Chapter 2. DC01 started. An owner-opened operator session [PC, WSL] (Run Command on a DC is a Tier-0 action).

## Steps

1. [PC, WSL] `lab/scripts/dc/hardening/Test-AdHardening.ps1` through `run-on-dc.py`. → The "before" findings. **LIVE**
2. [PC, WSL] `Set-AdTiering.ps1`, then `Enable-WindowsLaps.ps1`, through `run-on-dc.py`: [`lab/scripts/dc/hardening/README.md`](../../lab/scripts/dc/hardening/README.md), "Run it". **LIVE (no camera; show the output)**
3. [PC, WSL] `Test-AdHardening.ps1` again. → The "after" state. **LIVE**
4. [PC] Show the Tier 0 admin refused on a Tier 2 PC: **RECORD** [`lab/evidence/tier-gpo-proof/20261107T0150Z/`](../../lab/evidence/tier-gpo-proof/20261107T0150Z/) (E142; how it ran: [`lab/scripts/dc/tier-test/README.md`](../../lab/scripts/dc/tier-test/README.md)). Do not rerun it live here: it needs a second VM in another region.
5. [PC] Azure portal > Monitor > Alerts. → The Run Command alert `ala-vm-dc01-runcommand-*`, once for each script. It mails the security mailbox only when `enable_dc_run_command_alert_mail` is on; otherwise nobody is told. **LIVE**

## Say this (in your own words)

- DC01 has no public IP and no RDP or LDAPS from the internet: people come in through Bastion, scripts through Run Command, which raises an alert. No live alarm fires when a person signs in to DC01: the two DC-logon rules lost their sources, and the Bastion-only rule is written but not deployed. Also, any host in the virtual network can open RDP or WinRM to DC01 today. Backlog chapter [N06](backlog/N06-tier0-admin-path-bastion-only.md) closes the network path, behind a flag that is off. (ADR 0013, ADR 0036, ADR 0065)
- No computer sits in the lower tiers yet. A short test with one Tier 2 PC proved the refusal, but it sent the Tier 0 and build admin passwords to that PC. I reviewed the logs and rotated both. (E142, E142r, E178)
- In the first run the PingCastle risk score went from 58 to 50, and the verify script gave 35 PASS, 0 FAIL. Both scripts stopped on their first live apply and were fixed; the failed logs are kept. (evidence `ad-hardening/20261107T0057Z`, files 00, 02, 05, 07, 08)

## If it goes wrong

- Run Command times out: DC01 is deallocated. Start it; wait for the agent.
- A service breaks after tiering: read "Why the old admins stay out of Protected Users" in the hardening README.

## Undo

The scripts are not reversed in the lab. DC01 is deleted on Day 11.
