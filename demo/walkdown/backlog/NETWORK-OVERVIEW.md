# Networking part: overview

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

The network is one more access control. Identity decides who starts a session; the network decides where that session can go. Every chapter below pairs one network control with the identity control in front of it (ADR 0067). Nothing here is in the timed core run. Every part is off by default.

```mermaid
flowchart LR
  subgraph Internet
    user["Clinician or admin<br/>(Entra sign-in, MFA)"]
    entra["Microsoft Entra ID<br/>Conditional Access CA070 / CA071 / CA072<br/>PIM"]
    appproxy["Application proxy and<br/>Global Secure Access edge"]
  end

  subgraph hub["Hub VNet 10.40.0.0/24 (N01)"]
    afw["Azure Firewall<br/>allow rules only, default deny"]
    vpngw["VPN gateway VpnGw1AZ<br/>OpenVPN + Entra ID (N05)"]
    dnspr["DNS private resolver<br/>(N07, optional)"]
  end

  subgraph spoke["Lab VNet 10.42.0.0/16 (spoke)"]
    pe["snet-private-endpoints<br/>Key Vault + evidence store (N02)"]
    dc["snet-identity: DC01, Tier 0<br/>AD DS, AD CS, DNS (N06, N07)"]
    app["snet-apps: APP01<br/>site + private network connector (N03, N04)"]
    bas["AzureBastionSubnet<br/>Bastion, on demand (N06)"]
  end

  subgraph aws["AWS account"]
    ssm["Session Manager VPC<br/>no route out, 4 endpoints (N08)"]
  end

  user -- "sign-in" --> entra
  user -- "HTTPS, pre-authenticated" --> appproxy
  appproxy -. "outbound-only connector" .- app
  user -- "tunnel after CA072" --> vpngw
  vpngw --> afw
  afw -- "AD ports only" --> dc
  afw -- "443 only" --> app
  app -- "named FQDNs only" --> afw
  bas -- "RDP, PIM, recorded" --> dc
  dc -- "privatelink names" --> dnspr
  dc --> pe
  hub === spoke
  entra -- "PIM, SCIM" --> ssm
```

## How each chapter connects to the lab's identity controls

| Chapter | Network control | Identity control in front of it | Record |
|---|---|---|---|
| [N01](N01-hub-firewall-and-flow-logs.md) | Hub firewall, explicit allow, forced routes, flow logs | Tier 0 model: a member server reaches DC01 on AD ports only; drops toward Tier 0 alarm High | ADR 0060 |
| [N02](N02-private-endpoints-and-private-dns.md) | Private endpoints, private DNS, public access off | Entra-only data access (RBAC, ABAC, no shared keys) on the vault and the WORM store | ADR 0061 |
| [N03](N03-publish-an-app-with-application-proxy.md) | No inbound port: outbound-only connector | Entra pre-authentication, CA070, Kerberos SSO by constrained delegation | ADR 0062 |
| [N04](N04-identity-based-network-access-private-access.md) | One app segment through Global Secure Access | CA071: MFA and a compliant device per segment | ADR 0063 |
| [N05](N05-point-to-site-vpn-with-entra-sign-in.md) | Point-to-site VPN, firewall in the path | CA072: phishing-resistant MFA, sign-in every hour | ADR 0064 |
| [N06](N06-tier0-admin-path-bastion-only.md) | DC01 management ports from Bastion only | PIM activation, recorded Bastion session, alarm on any other path | ADR 0065 |
| [N07](N07-hybrid-dns-and-certificates.md) | Hybrid DNS; TLS on the internal site | AD CS trust; an expiry check before the outage | ADR 0066 |
| [N08](N08-aws-network-isolation.md) | AWS subnet with no route out, empty default group | Session Manager only, through the 2-hour PIM activation (ADR 0025) | ADR 0068 |

## Order: the fewest things billing at once

The whole `envs/dev` root has one Terraform state. An apply holds its lock until it ends, so two pull requests never apply at the same time. The VPN gateway takes 45 minutes or more to create (Learn), so the hub day builds everything that needs time in **one** pull request and does other work while that apply runs.

| When | Chapters, in order | What bills, and for how long | About |
|---|---|---|---|
| A DC day with chapter 10's Bastion hour | N06 (the Intune PC is the "other source"), then N02 at the end of the day, then N02's undo | Bastion Premium 1 h (already chapter 10's); the Intune PC about 30 min; one private endpoint for a few hours | $0.10 extra |
| One "hub day" (also a DC day) | 1. N01 step 1: **one hub PR** with `enable_net_hub`, `_firewall`, `_app_server`, `_flow_logs` and `_vpn`. 2. While that apply runs (45 to 60 min): N01 steps 2 to 7 as each part appears, and N03 step 1 once `vm-app01` runs. 3. After it ends: N03 steps 2 to 5 (the Bastion hour), N05 steps 1 to 4. 4. **One access-policy PR** for CA070 and CA072 (N03 step 6, N05 step 5), then N03 steps 7 to 9 and N05 steps 6 and 7. 5. N04 only inside an Entra Suite trial. 6. N07 last (its resolver PR is optional). 7. **One end-of-day PR** turns every flag off (N01 Undo). | Firewall Basic about 6 h ($2.43 with its IPs), VPN gateway about 6 h ($1.29 with its IP), APP01 about 6 h ($0.30), resolver 1 h ($0.49, optional), Bastion 1 h ($0.45), DC01 6 h ($1.03); flow-log storage, traffic analytics and their Log Analytics ingestion: cents for one day | about $6.00 |
| The AWS day (with chapter 12) | N08 | Chapter 12's 4 endpoints and t4g.micro, about 1 h more | about $0.10 (real money) |

Prices: Azure retail price API (eastus2) and AWS price pages, read 2026-12-05; DC01 `Standard_D2als_v7` at $0.172 an hour from RUN-PLAN; the Intune PC `Standard_B2s` at about $0.05 an hour. Total for the networking part: about $6.10 in Azure and $0.10 in AWS, plus a licence for N04 if no trial is available. The earlier plan ("start the gateway first, N01 while it builds") could not work: N01's PR would wait for the gateway's apply to end.

**Money rule, every day:** `terraform output net_billing_while_idle` is `[]`; `lab/bastion/capture.sh status` shows no Bastion; Azure portal > Firewalls, Virtual network gateways and Private endpoints show nothing from this part (the vault's own endpoint stays); in AWS, `enable_session_manager = false` after the AWS day.

## What bills while idle

| Resource | Rate | Flag |
|---|---|---|
| Azure Firewall | Basic $0.395/h, Standard $1.25/h | `enable_net_firewall` |
| Firewall public IPs | $0.005/h each (2 for Basic) | `enable_net_firewall` |
| VPN gateway + IP | $0.21/h + $0.005/h | `enable_net_vpn` |
| DNS private resolver | $180/month per endpoint (2), prorated | `enable_net_dns_resolver` |
| Private endpoint | $0.01/h each ($7.30 a month) + $0.50 a month for its DNS zone | `enable_net_private_endpoints` |
| APP01 | $0.0496/h running; its disk while deallocated, until `enable_net_app_server = false` | `enable_net_app_server` |
| Flow-log storage, traffic analytics, flow records in Log Analytics | cents a day; traffic analytics processing and ingestion are billed per GB (check the Network Watcher and Log Analytics price pages on the day) | `enable_net_flow_logs` |
| AWS interface endpoints | $0.01/h each (4) | `enable_session_manager` |

The hub VNet, the peering, `snet-apps`, its NSG, the route tables, the CA policies and the AWS route table and default group are free.
