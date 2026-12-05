# N01. Hub and spoke with a firewall

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Hub day, first (with N03 and N05, **run together, in this order: N01, N03, N05**) · 2 h · cost: Azure Firewall Basic $0.395 an hour + 2 public IPs $0.005 an hour each; APP01 $0.05 an hour; flow logs: storage cents, plus traffic analytics processing and the Log Analytics ingestion of the flow records (small for one day; Network Watcher and Log Analytics price pages, check on the day). About $1 for this chapter. **The firewall bills every hour it exists.**

**One pull request builds the hub for N01, N03 and N05.** The VPN gateway of N05 is created inside the same Terraform apply, and a gateway takes 45 minutes or more (Learn). The apply holds the `envs/dev` state lock until it ends, so no other pull request can apply in that time. Do N01's checks and N03's first step while it runs.

## Ticket (open it first)

- **Summary:** N01: hub VNet, Azure Firewall (explicit allow, default deny), forced routes, flow logs, one alarm
- **Priority:** Medium
- **Request:** Put the lab VNet behind a hub firewall. Only listed destinations leave the network, and the member server reaches DC01 only on AD ports. Drops raise an alarm. DC01's monitoring keeps working.
- **Done when:** APP01 reaches `login.microsoftonline.com`, cannot reach DC01 on 3389 or an unlisted website, the drop shows as a High alert, and DC01's Heartbeat stays fresh with the firewall in its path.

## Must already exist

Chapters 2 and 16 (DC01 built, Sentinel or Log Analytics alerts on). A DC day (DC01 running). The rule `lab/kql/firewall-deny-from-workload.kql` deployed as a scheduled rule (see "If it goes wrong"). The VPN users group of N05 (one test user).

## Steps

1. [PC, WSL] The hub PR (runbook 19, P1 to P11). In `lab.tfvars`: `enable_net_hub = true`, `enable_net_firewall = true`, `enable_net_app_server = true`, `enable_net_flow_logs = true`, `net_flow_log_storage_account_name = "stidlabflow<LAB_SUFFIX>"`, and N05's `enable_net_vpn = true`. → The plan adds the hub, the firewall, two route tables, APP01, two flow logs, GatewaySubnet, `vpngw-idlab` and its IP. Approve the apply. Start a timer. The apply runs 45 to 60 minutes. **LIVE**
2. [PC] While it runs, when Azure portal > Firewalls shows `afw-idlab` Succeeded: Firewall policy > Rule collections. → Only "allow-https-fqdns" and "allow-network". No Deny collection. In "allow-network": `dc01-azure-monitor-agent` (DC01 to the AzureMonitor service tag on 443). **LIVE**
3. [PC] When the route tables exist: Virtual networks > `vnet-identity-lab` > Subnets > `snet-apps` > Route table `rt-snet-apps`. → `0.0.0.0/0` and `10.42.2.0/24` to 10.40.0.4. **LIVE**
4. [PC, WSL] When `vm-app01` shows Running: `az vm run-command invoke -g rg-identity-lab -n vm-app01 --command-id RunPowerShellScript --scripts "Test-NetConnection login.microsoftonline.com -Port 443; Test-NetConnection 10.42.2.4 -Port 3389; Test-NetConnection example.com -Port 443"`. → True, False, False. Now start N03 step 1 (it does not need the apply to finish). **LIVE**
5. [PC] Azure portal > Log Analytics workspaces > `loga-idlab` > Logs: `AZFWNetworkRule | where Action != "Allow" | take 20`. → The 3389 drop, ActionReason "Default Action". **LIVE**
6. [PC] Microsoft Sentinel > Incidents (wait up to 10 minutes). → One High incident, "A workload address tried to reach Tier 0". **LIVE**
7. [PC] Logs: `Heartbeat | where Computer startswith "DC01" | summarize max(TimeGenerated)`. → Within the last 5 minutes, with the firewall in DC01's path. Then `AZFWNetworkRule | where Rule == "dc01-azure-monitor-agent" | take 5` shows the allows. **LIVE**
8. [PC] After the apply ends: Network Watcher > Flow logs. → `fl-spoke-idlab` and `fl-hub-idlab`, version 2, traffic analytics on. **LIVE**

## Say this (in your own words)

- The firewall has allow rules only. A flow that no rule allows is dropped by its default action, so the control is what the list does not contain. (ADR 0060)
- Traffic between the member server and the domain controller goes through the firewall in both directions, so the member server reaches DC01 on AD ports and nothing else. (ADR 0060, `modules/net-hub`)
- DC01's monitoring agent is on the allow list too: a network control must not blind the Tier-0 alarms. (ADR 0060 amendment)
- Basic costs $0.395 an hour and cannot block on threat intelligence; Standard costs $1.25 an hour and can. I create it for the session and delete it the same day. (Azure retail price API, 2026-12-05; Learn, "Azure Firewall features by SKU")

## If it goes wrong

- APP01 cannot reach `login.microsoftonline.com`: an allow rule is missing. Read the drop in `AZFWApplicationRule`. Fix the list in `additions-net.tf` in a PR. Never add a wildcard that the module refuses.
- DC01's Heartbeat stops: the AzureMonitor service tag does not cover an endpoint the agent uses. Read the drop in `AZFWNetworkRule` and `AZFWApplicationRule` for source 10.42.2.4 and add that host in a PR. Check on the day.
- The apply fails on the firewall's postcondition: Azure gave the firewall an address other than 10.40.0.4. Stop. The forced routes point at the wrong next hop.
- No incident: the KQL file is in the repo but not deployed. `modules/monitoring` does not render it yet. Paste the query into Sentinel > Analytics > Create > Scheduled query rule (frequency 5 minutes, lookback 1 hour) for this session.
- Flow log creation fails with a storage error: set `flow_log_storage_shared_key_enabled = true` in the module call for the session (not confirmed which way Network Watcher writes).

## Undo and stop billing

At the end of the hub day, after N07: one PR sets every networking flag of the day to `false` (`enable_net_firewall`, `enable_net_flow_logs`, `enable_net_vpn`, `enable_net_dns_resolver`, `enable_net_app_server`, `enable_net_access_policies`, `enable_net_hub`) and clears the CA070 and CA072 values. The gateway delete takes several minutes. Check `terraform output net_billing_while_idle` is `[]`. Azure portal > Firewalls and Virtual network gateways: none.
