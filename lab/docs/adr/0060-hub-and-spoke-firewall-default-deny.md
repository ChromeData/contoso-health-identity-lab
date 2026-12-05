# ADR 0060: Hub and spoke with Azure Firewall: explicit allow, default deny, forced routes

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** BUILT, tested with mocks (`modules/net-hub`, `envs/dev/additions-net.tf`, `lab/kql/firewall-deny-from-workload.kql`). Not run. Backlog chapter N01.
- **Date:** 2026-12-05 (amended 2026-12-05 after review 2: see the amendment below)
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.

## Context

The lab VNet (`vnet-identity-lab`, 10.42.0.0/16) has one control on traffic today: NSGs with the platform defaults.
The defaults deny the internet but allow every host in the VNet to reach every other host (`AllowVnetInBound`, priority 65000).
So a member server, the Intune PC or a VPN client can open any port on DC01.
Outbound traffic leaves through DC01's NAT gateway with no list of allowed destinations.
An identity engineer who says "identity is the perimeter" must still show where the network stops a stolen session.

## Options considered

1. **NSGs only, with explicit deny rules.** Free. They filter by address and port only: no FQDN rules, no central log of drops in one table.
2. **Azure Firewall in a hub, spokes peered, routes forced through it.** Microsoft's reference pattern. FQDN rules, one log table (`AZFWNetworkRule`), threat intelligence. It bills every hour it exists.
3. **A third-party network virtual appliance.** Needs a licence and a marketplace image. Not a Microsoft-native skill.

## Decision

Option 2, and keep option 1 under it (defence in depth).

- A hub VNet (10.40.0.0/24) peered with the lab VNet, which becomes the spoke.
- Azure Firewall **Basic** by default ($0.395 an hour). Standard ($1.25 an hour) is one variable away. Premium is refused.
- The policy has **Allow collections only**. A flow that no rule allows is dropped by the firewall's default action. Wildcard FQDNs are refused unless they are on Learn's connector URL list.
- A new workload subnet, `snet-apps` (10.42.4.0/24). Its NSG ends with an explicit deny-all at priority 4096 in both directions.
- Routes send `snet-apps` and `snet-identity` to the firewall for the internet **and for each other** (east-west to Tier 0), in both directions so the stateful firewall sees both halves.
- Firewall logs go to `loga-idlab` in resource-specific tables. VNet flow logs (optional flag) go to a storage account, with traffic analytics into the workspace.
- One alarm: `firewall-deny-from-workload.kql`. High when a workload address is dropped on its way to Tier 0.

## Consequences

- The firewall is the most expensive part of the networking backlog. It must be created and deleted on the same day. A session of 3 hours costs about $1.20 for Basic plus two public IPs ($0.03). Standard costs about $3.80 for the same 3 hours.
- Basic **cannot deny** on threat intelligence (alert only) and has **no DNS proxy**, so network rules use IP addresses, and FQDN filtering uses application rules (HTTP/HTTPS only). Learn, "Azure Firewall features by SKU".
- With `snet-identity` routed through the firewall, DC01's outbound uses the firewall instead of its NAT gateway. The NAT gateway still bills ($0.045 an hour) until `enable_dc` goes off. Check on the day with Network Watcher > Next hop.
- The forced routes use the firewall's address computed from the subnet (.4). A postcondition fails the apply if Azure gives another address.
- Not covered: application-rule drops (`AZFWApplicationRule`) have no alarm yet.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| A flow from APP01 to DC01 on 3389 is dropped | `AZFWNetworkRule`, Action Deny, ActionReason "Default Action" | 1 row, 1 High alert |
| APP01 reaches `login.microsoftonline.com` | connector status in Entra admin center | Active |
| Firewall exists for less than one working day | Azure activity log: create and delete times | under 8 hours |

## Amendment 2026-12-05: DC01's monitoring, and one hub pull request (review 2)

- **DC01's monitoring agent is allowed.** The forced route on `snet-identity`
  sends DC01's internet traffic to the firewall, and the first allow list
  had no rule for the Azure Monitor Agent. While the firewall existed,
  DC01's Heartbeat and SecurityEvent rows (the data of every Tier-0
  detection) would have stopped. `additions-net.tf` now has a network rule
  `dc01-azure-monitor-agent`: `snet-identity` to the `AzureMonitor` service
  tag on TCP 443, only with `enable_dc`. A root test checks it. Runbook N01
  step 7 checks that DC01's Heartbeat stays fresh. The service tag is from
  Learn ("Azure Monitor agent network configuration"); check on the day.
- **One pull request builds the hub.** The VPN gateway (N05) takes 45
  minutes or more inside an apply, and the apply holds the state lock, so
  "start the gateway, do N01 while it builds" could not work. The hub PR
  turns on the hub, the firewall, APP01, the flow logs and the gateway
  together; N01's checks run while that apply runs (NETWORK-OVERVIEW.md).
- **Cost said fully.** Flow logs also bill traffic analytics processing and
  the Log Analytics ingestion of the flow records: cents for one day.

## Revisit trigger

A second workload spoke, an on-premises site-to-site link, or a need for TLS inspection (Premium).

## Evidence

- Code: `lab/terraform/modules/net-hub/`, tests `tests/hub.tftest.hcl` (19 runs, 11 broken on purpose).
- Break tests: `lab/scripts/network/break-tests.sh` (4 of its 9 breaks are in this module).
- Origin: the owner's archived lab 17 (`PAM-Cloud-Labs-public/archive/lab-17-azure-data-lake-network`), mock-tested 2026-12-02, never applied.

## Sources (read 2026-12-05)

- Azure retail price API, eastus2: Azure Firewall Basic Deployment $0.395/h, Standard Deployment $1.25/h, Standard Data Processed $0.016/GB, Basic Data Processed $0.065/GB; Standard IPv4 static public IP $0.005/h. https://prices.azure.com/api/retail/prices
- Azure Firewall pricing page: capacity units are "optional and used for prescaling"; no charge unless prescaling is enabled. https://azure.microsoft.com/pricing/details/azure-firewall/
- Learn, "Azure Firewall features by SKU" (ms.date 2026-11-04). https://learn.microsoft.com/azure/firewall/features-by-sku
- Learn, "Virtual network flow logs" (ms.date 2026-02-10): storage account in the same region required; $0.50/GB after 5 GB a month free (retail API "VNet Flow Logs Collected"). https://learn.microsoft.com/azure/network-watcher/vnet-flow-logs-overview
- Learn, "Azure Monitor Logs reference - AZFWNetworkRule" (ms.date 2026-07-27).
