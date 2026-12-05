# N06. The admin path to Tier 0

DC day, with chapter 10's Bastion hour · 1.5 h · cost: Bastion Premium $0.45 an hour (already in chapter 10's hour); the Intune PC (`vm-win11-01`, Standard_B2s, about $0.05 an hour) for about 30 minutes as the "other source"; the NSG rules and the alarm are free.

## Ticket (open it first)

- **Summary:** N06: DC01 reachable for management only through Bastion; NSG says so; alarm on any other path
- **Priority:** High
- **Request:** Write the admin path into DC01's network rules: RDP and SSH from AzureBastionSubnet only, management ports denied from every other source. The alarms agree with Bastion.
- **Done when:** RDP from another VNet host (the Intune PC) to DC01 opens before the change and is refused after it, and a Bastion session works, is recorded and raises no incident. (The alarm on a non-Bastion logon is proven by its harness cases, not live: a port test is not a logon.)

## Must already exist

Chapter 10 (Bastion capture, PIM-Demo-Readers). Chapter 16 (Sentinel). The Intune PC (`enable_intune_vm`, chapter 32's CA005 device), started for this chapter: it is in `vnet-identity-lab` and reaches DC01 directly, with no firewall in between. APP01 is not needed; on the hub day the firewall would drop the test for its own reasons, so the NSG would prove nothing.

## Steps

1. [PC] Azure portal > Network security groups > `nsg-vm-dc01` > Inbound security rules. → No custom rule: only the defaults. Point at AllowVnetInBound: any VNet host may open RDP today. **LIVE**
2. [PC, WSL] Start `vm-win11-01`. `az vm run-command invoke -g rg-identity-lab -n vm-win11-01 --command-id RunPowerShellScript --scripts "Test-NetConnection 10.42.2.4 -Port 3389"`. → TcpTestSucceeded True: the gap, shown. **LIVE**
3. [PC, WSL] PR, one line in `lab/terraform/envs/dev/main.tf`, module "dc_vm": `admin_path_rules_enabled = true`. → The plan changes `nsg-vm-dc01`: 2 rules added. **LIVE**
4. [PC, WSL] Step 2's command again. → TcpTestSucceeded False. Stop `vm-win11-01`. **LIVE**
5. [PC] Deploy `lab/kql/dc-interactive-logon-not-via-bastion.kql` for this session (Sentinel > Analytics > Create > Scheduled query rule, frequency 5 minutes, lookback 1 hour). Show that the core rule `dc-logon-outside-operator-allowlist.kql` already skips AzureBastionSubnet (its `BastionRanges` line, amendment 2026-12-05). **LIVE**
6. [PC] Chapter 10 steps 3 to 6: Bastion up, PIM activation, Connect > Bastion to DC01, recording, Bastion down. → The desktop; the recording plays. **LIVE**
7. [PC] Microsoft Sentinel > Incidents. → No incident for the Bastion session. Say: step 2 was a port test, not a logon, so it raises nothing; the alarm's positive cases (a logon from 10.0.1.50 or a public address) are in `lab/monitoring/kusto-harness/cases/`. **LIVE**
8. [PC] Defender for Cloud > Workload protections > Just-in-time VM access. → DC01 is not a candidate (no public IP). Say why the lab does not use JIT (ADR 0065). **LIVE**

## Say this (in your own words)

- There is no public RDP or SSH port on Tier 0: a person reaches DC01 only through Bastion, after a PIM activation, and the session is recorded. The one public management port in the lab is the D03 Linux test server's SSH, from my own address, while it exists. (ADR 0013 amendment, ADR 0036, ADR 0072 amendment, chapter 10)
- Before this change, the default rule AllowVnetInBound let any host in the network open RDP to the domain controller; now the NSG allows Bastion and denies everyone else. (ADR 0065)
- Just-in-time VM access opens a port to an IP for a while; it needs Defender for Servers Plan 2 and does not work with a firewall policy. The lab has no port to open. (Learn, "Understand just-in-time VM access", 2026-07-03)

## If it goes wrong

- Step 2 says False before the change: the Intune PC is not running, or its subnet changed. Read `vm-win11-01` > Networking. Do not use APP01 on a hub day: the firewall drops 3389 on its own.
- The Bastion session fails after step 3: the Bastion subnet prefix in `capture.sh` (10.42.250.0/26) and the NSG variable differ. They must match.
- A High incident fires for the Bastion session: DC01 logged a source address outside 10.42.250.0/26. Read `SecurityEvent | where EventID == 4624 and LogonType == 10 | project IpAddress`. Check on the day.

## Undo

PR: remove the line from step 3 (the NSG goes back to the defaults), or keep it: it is the design. `capture.sh down` and `capture.sh status`: no Bastion. `vm-win11-01` stopped.
