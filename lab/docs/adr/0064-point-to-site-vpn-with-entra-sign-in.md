# ADR 0064: Point-to-site VPN that signs in with Microsoft Entra ID, under Conditional Access

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** BUILT, tested with mocks (`modules/net-hub` `vpn_gateway_enabled`, `modules/net-access-policies` CA072). Not run. Backlog chapter N05.
- **Date:** 2026-12-05 (amended 2026-12-05 after review 2: see the amendment below)
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.

## Context

The hospital still runs a VPN for remote staff and vendors. Its identity team must run both generations: the network tunnel (this chapter) and per-app access (N03, N04).
A classic Azure point-to-site VPN uses certificates or RADIUS. Neither passes through Conditional Access.
With Microsoft Entra ID authentication, the Azure VPN Client signs in to Entra, so Conditional Access and MFA apply to the tunnel.

## Options considered

1. **Certificate authentication.** A client certificate on each device. No Conditional Access, revocation by certificate list.
2. **RADIUS to NPS with the MFA extension.** Needs a Windows NPS server. More moving parts.
3. **Microsoft Entra ID authentication, OpenVPN.** Conditional Access on the "Azure VPN" sign-in. Needs a non-Basic, route-based gateway.

## Decision

Option 3.

- Gateway **VpnGw1AZ** (Generation1), route-based, in the hub's `GatewaySubnet` (/27), Standard zone-redundant public IP. Learn says VpnGw1-5 (non-AZ) "should not be used to create new VPN gateways", and Basic cannot use Entra ID authentication.
- Tunnel OpenVPN only, authentication `AAD` only: no certificate or RADIUS path around Conditional Access.
- Audience: the **Microsoft-registered** Azure VPN Client, `c632b3df-fb67-4d84-bdcf-b95ad541b5c8`. The manually registered client (`41b23e61-...`) retires on 2028-03-31; the module refuses it.
- Client pool 172.16.201.0/24. With the firewall on (N01), VPN traffic to the spoke is forced through it, so a VPN user meets the same allow list: 443 to APP01 only.
- **CA072**: phishing-resistant MFA strength and sign-in every hour, for one VPN users group, break-glass excluded, report-only first.

## Consequences

- Creation takes "45 minutes or more" (Learn). Start it first in the session.
- The gateway bills $0.21 an hour plus its public IP $0.005 an hour, and $0.01 an hour per connected client. A 3-hour session (with the 45-minute build inside it) is about $0.68.
- Not confirmed: whether CA can target `c632b3df-...` by app id before its service principal exists in the tenant. Check on the day in Conditional Access > Target resources (search "Azure VPN").
- The Azure VPN Client for Windows is supported on Windows 11 only (Learn). The Linux client retired on 2026-08-31.
- The VPN does NOT give a path to DC01's management ports: ADR 0065's NSG rules deny them from every source but Bastion, and `dc-interactive-logon-not-via-bastion.kql` alerts on an RDP logon from the VPN pool.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| The tunnel asks for Entra sign-in with MFA | Azure VPN Client, Entra sign-in log | interactive sign-in, CA072 evaluated |
| A VPN client reaches APP01:443 | browser | the site |
| A VPN client cannot reach DC01:3389 | Test-NetConnection | False; firewall drop row (High) |

## Amendment 2026-12-05: the gateway is built in the hub pull request (review 2)

The first plan started the gateway in its own PR and ran N01 and N03 while
it built. That cannot work: the gateway is created inside a Terraform
apply that holds the `envs/dev` state lock for 45 minutes or more, so no
other PR can apply in that time. The gateway is now part of N01's hub PR
(`enable_net_vpn = true` with the hub, firewall, APP01 and flow logs), and
CA072 goes in one later access-policy PR with CA070, after the first VPN
sign-in has put the Azure VPN service principal in the tenant. The gateway
then exists for the whole hub day: about 6 hours, $1.29 with its IP.

## Revisit trigger

Microsoft changes the audience again, or Private Access (ADR 0063) replaces the VPN for every use.

## Sources (read 2026-12-05)

- Learn, "Configure P2S VPN gateway for Microsoft Entra ID authentication: Microsoft-registered client" (updated 2026-09-16): audience, issuer with trailing slash, OpenVPN, no Basic, retirement 2028-03-31, Windows 11 client. https://learn.microsoft.com/azure/vpn-gateway/point-to-site-entra-gateway
- Learn, "About gateway SKUs" (updated 2026-10-28) and "Tutorial: Create and manage a VPN gateway" (ms.date 2025-06-24): "45 minutes or more", GatewaySubnet /27.
- Azure retail price API, eastus2: VpnGw1AZ $0.21/h, VpnGw1 $0.19/h, P2S Connection $0.01/h, Standard public IP $0.005/h.
