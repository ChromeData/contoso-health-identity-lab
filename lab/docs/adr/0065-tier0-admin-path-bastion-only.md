# ADR 0065: The admin path to Tier 0 is Azure Bastion only, written into the NSG and watched

- **Status:** BUILT, tested with mocks (`modules/dc-vm` `admin_path_rules_enabled`, off by default; `lab/kql/dc-interactive-logon-not-via-bastion.kql` with 9 harness cases). Not run. Bastion itself RAN twice in the first run (E133, E186). Backlog chapter N06. Builds on ADR 0013 (amended 2026-11-08) and ADR 0036.
- **Date:** 2026-12-05 (amended 2026-12-05 after review 2: see the amendment below)
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.

## Context

ADR 0013's amendment removed DC01's public IP and its RDP and LDAPS rules. A person now reaches DC01 through Azure Bastion, behind a PIM activation, recorded (lab/bastion).
But the "only" in "only through Bastion" is the NSG's default rules, not a written rule. `AllowVnetInBound` (65000) lets any host in the VNet open RDP, SSH or WinRM to DC01: the Intune PC, APP01 (N03), and a VPN client (N05) once the hub is peered.
The lab's alarm `dc-logon-outside-operator-allowlist.kql` treats any RDP from a private address as lateral movement ("the lab has no jump host"). Bastion is that jump host now, so every recorded Bastion session raises a High incident.

## Options considered

1. **Keep the defaults.** Every new subnet becomes an admin path to Tier 0 by accident.
2. **Defender for Cloud just-in-time VM access.** It opens NSG or Azure Firewall rules to the requester's IP for a set time. It needs Defender for Servers Plan 2 ($0.02 an hour per server, retail API; a P2 trial meter exists). Learn: it "doesn't support VMs protected by Azure Firewalls controlled by Azure Firewall Manager" and the firewall "can't use Firewall policies". DC01 has no public IP to open, and the hub firewall uses a policy. It solves a problem this design no longer has.
3. **Write the admin path into DC01's NSG and alert on any other path.** Free.

## Decision

Option 3. JIT is recorded as "not applicable here" with the reason above.

- With `admin_path_rules_enabled = true` (a one-line change in `envs/dev/main.tf`, module "dc_vm"), DC01's NSG gets two rules:
  - 100 Allow TCP 22, 3389 from `AzureBastionSubnet` (10.42.250.0/26) to DC01.
  - 200 Deny TCP 22, 3389, 5985, 5986 from any source.
  AD protocols (Kerberos, LDAP, DNS, SMB) are untouched: members still need them.
- A new alarm, `dc-interactive-logon-not-via-bastion.kql`: RDP (type 10 or 7) on DC01 from any address outside the Bastion subnet. High for a success, Medium for a failure.
- The older rule needs one change to agree: exclude the Bastion subnet from its private-address branch. (Done in the core on 2026-12-05: see the amendment.)
- Scripts keep using Run Command (SYSTEM, no network logon), which has its own activity-log alert.

## Consequences

- The Bastion subnet prefix is fixed in two places (lab/bastion/capture.sh and the NSG variable). If one changes, the other must.
- Bastion Premium bills $0.45 an hour while it exists (recording); Basic would be $0.19 but cannot record. The chapter keeps Premium for one hour, like chapter 10.
- Not confirmed: that DC01 logs the Bastion instance's private address in `IpAddress` with LogonType 10. One Bastion session on the day proves it.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| RDP to DC01 from APP01 | `Test-NetConnection 10.42.2.4 -Port 3389` on APP01 | False |
| RDP to DC01 through Bastion | Bastion session | desktop; recording |
| The new alarm stays quiet for Bastion, fires for anything else | Sentinel incident list; harness cases | 0 incidents for Bastion; High for a test from inside |

## Amendment 2026-12-05: the core alarm is fixed in the core, and the proof uses the Intune PC (review 2)

- **The alarm.** Core chapters 10 and 31 use Bastion, so the core rule
  `dc-logon-outside-operator-allowlist` raised a High incident for every
  recorded session. Leaving the fix as a hand-written edit in an optional
  chapter was wrong. The rule, its SPL twin and the rendered Splunk search
  now skip AzureBastionSubnet (10.42.250.0/26), with a harness case
  `bastion-rdp-session`. Runbook N06 no longer edits code.
- **The other source.** N06 used APP01 as the non-Bastion source, but APP01
  exists only on the hub day, where the firewall drops 3389 for its own
  reasons, so the NSG would prove nothing. N06 now uses the Intune PC
  (`vm-win11-01`, in `vnet-identity-lab`, no firewall in its path): RDP to
  DC01 opens before the change and is refused after it.
- **What the chapter can prove live.** A port test is not a logon, so it
  raises no alarm. The alarm's positive cases are in its harness file; the
  live proof is that a Bastion session raises nothing.
- **Wording.** "No public RDP or SSH port anywhere in the lab" became "no
  public management port on Tier 0": the D03 Linux test server has SSH from
  the operator's /32 while it exists (ADR 0072 amendment).

## Revisit trigger

A second Tier-0 server, a Bastion in the hub instead of the spoke, or a change to the Bastion subnet.

## Evidence

- `lab/terraform/modules/dc-vm/tests/admin_path.tftest.hcl` (4 runs; the existing 19 still pass).
- `lab/monitoring/kusto-harness/cases/dc-interactive-logon-not-via-bastion.json` (`harness.py check` OK; not run on a KQL engine).

## Sources (read 2026-12-05)

- Learn, "Understand just-in-time virtual machine access" (ms.date 2026-07-03): Defender for Servers Plan 2; NSG and Azure Firewall rules; not with Firewall Manager or firewall policies. https://learn.microsoft.com/azure/defender-for-cloud/just-in-time-access-overview
- Azure retail price API, eastus2: Azure Bastion Basic $0.19/h, Standard $0.29/h, Premium $0.45/h; Defender for Servers Standard P2 Node $0.02/h.
- `lab/bastion/README.md` (runs of 2026-11-07 and 2026-11-10).
