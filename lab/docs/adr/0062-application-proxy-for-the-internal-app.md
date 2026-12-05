# ADR 0062: Publish the internal app with Microsoft Entra application proxy, Kerberos SSO and Conditional Access

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** BUILT, tested with mocks and Pester (`modules/net-app-server`, `modules/net-access-policies` CA070, `lab/scripts/network/app-proxy/`). Not run. Backlog chapter N03.
- **Date:** 2026-12-05 (amended 2026-12-05 after review 2: see the amendment below)
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.

## Context

Clinicians need one internal web app ("Clinical Handbook") from home.
The lab has no published on-premises app (ADR 0011 left remote access out).
The old answer is a VPN or a reverse proxy in a perimeter network. Both open an inbound port and authenticate at the edge, or not at all.

## Options considered

1. **Point-to-site VPN** (chapter N05). Puts the device on the network. Too much access for one web page.
2. **Entra application proxy with Entra pre-authentication.** No inbound port: an outbound-only connector. Conditional Access runs before any packet reaches the server. Kerberos SSO to a Windows-authentication site. Licence: Entra ID P1 or P2.
3. **Entra Private Access** (chapter N04). Any port and protocol, but needs a separate licence and a client on the device.
4. **Azure Application Gateway with a public IP.** Inbound port, and a second identity integration to build.

## Decision

Option 2.

- **APP01**, a Windows Server member server in `snet-apps`, no public IP. It runs the site (IIS, Windows authentication, anonymous off) and the Microsoft Entra private network connector. Not DC01: a web server and an internet-connected agent do not belong on Tier 0.
- **Pre-authentication: Microsoft Entra ID**, never passthrough. Learn's words: "Keep this as the default option so that you can take advantage of Microsoft Entra security features like Conditional Access and multifactor authentication."
- **SSO: Kerberos constrained delegation** (protocol transition) from APP01$ to `HTTP/app01.<domain>` only. The page prints the user the site sees, which proves SSO.
- **CA070**: MFA strength and sign-in every 8 hours, for the app group only, break-glass excluded, report-only first.
- **Network**: outbound 443 and 80 only, to the hosts on Learn's connector list, through the hub firewall when N01 is on.
- **As code where possible**: the VM and the policy in Terraform; the domain join, KCD and site by run command; the app publishing by Graph (the azuread provider has no `onPremisesPublishing`). The offline-join blob is passed as a protected parameter and never printed (`join-app01.py`).

## Consequences

- KCD is a Tier-0 write on a computer object, made by run command on DC01. The Run Command alert fires. Expected.
- The connector registration needs a person signed in on APP01 as Application Administrator (Bastion session). It cannot be scripted without a stored credential.
- From 2026-06-30, application proxy no longer grants admin consent for User.Read on new apps (Learn). The script grants it explicitly.
- Windows Server 2019 and later need HTTP/2 off in WinHTTP for application proxy web apps (Learn). The install script sets it.
- APP01 costs $0.0496 an hour while it runs and deallocates every evening.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| The external URL asks for Entra sign-in first | browser, signed out | Entra sign-in page, not the site |
| The site sees the user, not the connector | the page text | `CORP\<user>`, "Negotiate"/"Kerberos" |
| CA070 evaluated | Entra sign-in log, Conditional Access tab | CA070 report-only "success" or "failure" |
| No inbound rule on APP01 | NSG rules output `apps_nsg_rules` | only Bastion RDP and the deny |

## Amendment 2026-12-05: APP01 is a Tier 1 server, and no Domain Admin signs in to it (review 2)

- **The OU.** `10-Prepare-App01-OnDc.ps1` joined APP01 to the default
  Computers container, where chapter 11's GPO "Tier0 - Deny logon to Tier1
  and Tier2" does not apply. `join-app01.py` now passes
  `OuDn=OU=Servers,OU=Tier1,<domain>` by default, so the GPO covers APP01
  (tests in `lab/scripts/network/tests/test_join_app01.py`).
- **The sign-in.** The first runbook installed the connector in a Bastion
  session as a Domain Admin: a Tier-0 credential on an internet-connected
  member server. The install needs a local administrator on APP01 and an
  Entra Application Administrator in the wizard, nothing more. Runbook N03
  signs in as APP01's local admin (`appadmin`; `terraform output -raw
  net_app01_admin_password`, or the LAPS password once LAPS has rotated
  it).

## Revisit trigger

A second published app, a header-based app (needs PingAccess or another method), or a move to Private Access (ADR 0063).

## Evidence

- `lab/terraform/modules/net-app-server/tests/app_server.tftest.hcl`, `lab/terraform/modules/net-access-policies/tests/access_policies.tftest.hcl`.
- `lab/scripts/network/tests/Network.Tests.ps1` (Graph bodies, delegation scope), `test_join_app01.py` (the blob never on a command line).

## Sources (read 2026-12-05)

- Learn, "Add an on-premises application for remote access through application proxy in Microsoft Entra ID" (updated 2026-07-10): "A Microsoft Entra ID P1 or P2 subscription"; Application Administrator; the User.Read consent change of 2026-06-30. https://learn.microsoft.com/entra/identity/app-proxy/application-proxy-add-on-premises-application
- Learn, "Publish on-premises apps with Microsoft Entra application proxy" (ms.date 2026-03-10): outbound-only connector on ports 80 and 443; pre-authentication; KCD for IWA.
- Learn, "How to configure connectors for Microsoft Entra Private Access" (ms.date 2026-05-26): Windows Server 2016 or later, TLS 1.2, HTTP/2 off, the URL list, menu Global Secure Access > Connect > Connectors > Download connector service.
- Learn, "Configure application proxy using Microsoft Graph APIs" (ms.date 2024-05-20): template 8adf8e6e-67b2-4cf2-a259-e3dc5476c621, beta `onPremisesPublishing`, `onPremisesKerberos`.
- Azure retail price API: Virtual Machines BS Series Windows B2s $0.0496/h, eastus2.
