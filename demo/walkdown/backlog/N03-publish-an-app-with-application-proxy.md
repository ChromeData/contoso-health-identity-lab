# N03. Publish an internal app without a VPN

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Hub day, after N01 step 1 (**run with N01 and N05**) · 2.5 h · cost: APP01 $0.05 an hour; DC01 running; Bastion Premium $0.45 for one hour (connector sign-in); application proxy has no Azure charge. About $1. Licence: Entra ID P1 or P2 (in the M365 E5 trial).

## Ticket (open it first)

- **Summary:** N03: Clinical Handbook published by Entra application proxy, pre-authentication, Kerberos SSO, CA070
- **Priority:** Medium
- **Request:** Clinicians reach one internal web app from anywhere, with no inbound port and no VPN. Entra signs them in first, Conditional Access applies, and the site sees their AD account. No Tier-0 credential is used on the app server.
- **Done when:** a test user opens the external URL, passes MFA, and the page shows `CORP\<user>`; CA070 shows in the sign-in log; APP01 is in the Tier 1 servers OU.

## Must already exist

N01 step 1 (the hub PR: hub, firewall, APP01). APP01 can be joined while that apply still runs, once `vm-app01` shows Running. Chapters 2 and 7 (DC01 with the domain, premium tier). Chapter 11 (`Set-AdTiering.ps1`: `OU=Servers,OU=Tier1` and its "Tier0 - Deny logon" GPO). An app group `App-ClinicalHandbook` with one test user. An owner-opened write session (run command on two VMs).

## Steps

1. [PC, WSL] `python3 lab/scripts/network/app-proxy/join-app01.py --domain <AD domain>` (add `--plan` first to read the two commands). → Step 1 on DC01: APP01's computer account in `OU=Servers,OU=Tier1`, KCD to `HTTP/app01.<domain>`; step 2 on APP01: exit 0. APP01 restarts. **LIVE**
2. [PC, WSL] `lab/scripts/operator/op bash lab/bastion/capture.sh up` (about 11 minutes). Then Azure portal > `vm-app01` > Connect > Bastion, as APP01's local admin `.\appadmin`, not as a domain account. Password: `terraform output -raw net_app01_admin_password` (off camera). If it is refused, Windows LAPS has rotated it after the join: read the current one on DC01 with `Get-LapsADPassword -Identity APP01 -AsPlainText` (check on the day). **LIVE**
3. [PC, in the Bastion session] Edge > `entra.microsoft.com` > Global Secure Access > Connect > Connectors > Download connector service > Accept terms & Download > run it > sign in as an Entra Application Administrator. → The wizard says the connector is registered. **LIVE**
4. [PC] Entra admin center > Global Secure Access > Connect > Connectors. → APP01, status Active (green). Then `capture.sh down`. **LIVE**
5. [PC, pwsh] `Connect-MgGraph -Scopes Application.ReadWrite.All,DelegatedPermissionGrant.ReadWrite.All,AppRoleAssignment.ReadWrite.All`, then `lab/scripts/network/app-proxy/New-AppProxyApplication.ps1 -InternalUrl http://app01.<domain>/ -ExternalUrl https://clinicalhandbook-<tenant>.msappproxy.net/ -KerberosSpn HTTP/app01.<domain> -GroupObjectId <App-ClinicalHandbook id>`. Run with `-WhatIf` first. → `appId=...`. **LIVE**
6. [PC, WSL] After N01's apply has ended: the access-policy PR, shared with N05 step 5: `enable_net_access_policies = true`, `net_ca070_app_id = "<appId>"`, `net_ca070_group_object_ids = ["<group id>"]`. → CA070 planned, report-only. **LIVE**
7. [PC] Entra admin center > Entra ID > Enterprise apps > Clinical Handbook > Application proxy. → Pre Authentication: Microsoft Entra ID; Single sign-on: Integrated Windows Authentication. **LIVE**
8. [PC, private browser window] The external URL as the test user. → Entra sign-in and MFA, then the page: `CORP\<user>`, Negotiate. **LIVE**
9. [PC] Entra ID > Sign-in logs > the sign-in > Conditional Access. → CA070, report-only result. **LIVE**

## Say this (in your own words)

- The connector only dials out on 443 and 80, so APP01 has no inbound port; with Entra pre-authentication no request reaches it without a token. (ADR 0062; Learn, "Publish on-premises apps with Microsoft Entra application proxy")
- Single sign-on is Kerberos constrained delegation: APP01's computer account may ask for a ticket to its own web site and nothing else. (ADR 0062, `10-Prepare-App01-OnDc.ps1`)
- APP01 is a Tier 1 server: it sits in the Tier 1 servers OU, where a Domain Admin cannot sign in, and I installed the connector as its local admin. (ADR 0062 amendment, chapter 11)
- Application proxy needs Entra ID P1 or P2. Since 2026-06-30 new apps need an explicit admin consent for User.Read. (Learn, "Add an on-premises application", 2026-07-10)

## If it goes wrong

- Step 1 fails with "djoin /provision failed": `OU=Servers,OU=Tier1` does not exist. Run chapter 11's `Set-AdTiering.ps1` first; do not join APP01 to the default container.
- The page shows the connector's computer account or a 401: KCD is wrong. Read `msDS-AllowedToDelegateTo` on APP01 (step 1 output) and the SPN in the app's single sign-on settings.
- Connector stays inactive: the firewall drops a host. `AZFWApplicationRule | where Action != "Allow"` names it. Learn's URL list is in `additions-net.tf`.
- "Bad Gateway" from the connector: HTTP/2 is still on (Windows Server 2022). The install script sets the registry key; APP01 needs a restart.

## Undo and stop billing

Delete the enterprise app (Entra ID > Enterprise apps > Clinical Handbook > Properties > Delete). The end-of-day PR in N01's Undo clears `net_ca070_app_id` and sets `enable_net_app_server = false` with the other flags. Check `capture.sh status`: no Bastion. Delete the APP01 computer object from `OU=Servers,OU=Tier1` (Active Directory Users and Computers on DC01).
