# N05. Remote access the classic way, with Entra sign-in

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Hub day, after N01 and N03 (**run with N01 and N03**: N01's hub PR builds this gateway) · 1 h 30 min of steps, plus the gateway build inside N01's apply ("45 minutes or more": Learn) · cost: VpnGw1AZ $0.21 an hour + public IP $0.005 an hour + $0.01 an hour per connected client, from the hub PR until the end-of-day PR. About $1.20 for a 6-hour hub day.

## Ticket (open it first)

- **Summary:** N05: point-to-site VPN on VpnGw1AZ with Entra ID sign-in, CA072, firewall in the path
- **Priority:** Medium
- **Request:** Show the classic remote-access path done well: the tunnel signs in with Entra ID, Conditional Access applies, and the VPN user reaches the internal site only.
- **Done when:** the Azure VPN Client connects after MFA, APP01:443 answers, DC01:3389 does not, and the sign-in log shows CA072.

## Must already exist

N01 step 1 applied: the hub PR had `enable_net_vpn = true`, so `vpngw-idlab` exists (the firewall makes the "only 443 to APP01" true). `tenant_id` set in CI. A VPN users group with one test user. Windows 11 with the Azure VPN Client (Microsoft Store) on this PC.

## Steps

1. [PC] Azure portal > Virtual network gateways > `vpngw-idlab` > Point-to-site configuration. → Tunnel type OpenVPN (SSL), authentication Microsoft Entra ID, audience `c632b3df-fb67-4d84-bdcf-b95ad541b5c8`. Select Download VPN client. **LIVE**
2. [PC] Azure VPN Client > + > Import > `AzureVPN\azurevpnconfig.xml` > Connect, as the test user. → Entra sign-in with a passkey (phishing-resistant), then Connected. This first sign-in also puts the Azure VPN service principal in the tenant, which CA072 needs. **LIVE**
3. [PC] `Test-NetConnection 10.42.4.4 -Port 443` and `Test-NetConnection 10.42.2.4 -Port 3389`. → True, False. **LIVE**
4. [PC] Log Analytics: `AZFWNetworkRule | where SourceIp startswith "172.16.201."`. → The 443 allow and the 3389 drop; the alarm raises a High incident. **LIVE**
5. [PC, WSL] The access-policy PR, shared with N03 step 6 (one apply for both): `enable_net_access_policies = true`, `net_ca072_group_object_ids = ["<VPN group id>"]`, and N03's CA070 values. → CA070 and CA072 planned, report-only. **LIVE**
6. [PC] Disconnect, connect again. Entra ID > Sign-in logs > the VPN sign-in > Conditional Access. → CA072 report-only result. Check: the resource name is "Azure VPN". **LIVE**
7. [PC] Disconnect. **LIVE**

## Say this (in your own words)

- The VPN signs in with Entra ID over OpenVPN, so Conditional Access and MFA apply to the tunnel itself; Basic gateways cannot do this. (ADR 0064; Learn, "Configure P2S VPN gateway for Microsoft Entra ID authentication")
- A VPN user meets the same firewall as everyone else: 443 to the app server, and the domain controller's management ports are denied. (ADR 0060, ADR 0065)
- The gateway is $0.21 an hour and takes about 45 minutes to create, so I build it once, in the same change as the hub, and delete it the same day. (Azure retail price API, 2026-12-05; Learn tutorial; ADR 0064 amendment)

## If it goes wrong

- The client says the audience is wrong: the profile came from a gateway with the old audience. Download it again after step 1.
- Connected but nothing answers: the spoke peering has `use_remote_gateways` only after the gateway exists. Re-run the plan; it must show no change.
- CA072 cannot be saved by Terraform ("application not found"): the Azure VPN service principal is not in the tenant yet. Connect once (step 2), then re-apply. Check on the day.

## Undo and stop billing

The end-of-day PR in N01's Undo sets `enable_net_vpn = false` with the other flags. The gateway delete takes several minutes; check Azure portal > Virtual network gateways: none. Remove the VPN profile from the client.
