# Backlog index: networking (N01-N08)

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Status for every row: **BUILT, tested with mocks, not run** (code, mocked `terraform test`, offline script tests, harness cases checked without an engine), except N04's Private Access set-up, which is **DESIGNED** (portal steps; only its CA071 policy is code). Nothing here has touched a tenant or a cloud account. Prices: Azure retail price API (eastus2) and vendor pages, read 2026-12-05. Order and day plan: [NETWORK-OVERVIEW.md](NETWORK-OVERVIEW.md). Tickets: [jira-tickets-backlog.csv](jira-tickets-backlog.csv) (all 25 backlog chapters).

**Run together:** N01, N03 and N05 share one hub pull request and one apply (the VPN gateway is built inside it), so they run on one hub day, in that order. N07 and N04 follow on the same day if you run them.

| # | What it shows | Why the hospital needs it | Cost for one session; what bills while idle | Licence; trials cover it? | Owner hours | Must exist first | Status |
|---|---|---|---|---|---|---|---|
| [N01](N01-hub-firewall-and-flow-logs.md) | Hub VNet, Azure Firewall with allow rules only, forced routes (east-west to Tier 0 too), explicit-deny NSG, flow logs, one alarm; DC01's monitoring kept on | A stolen session on a member server must not reach the domain controller; only named destinations leave the network | About $1 (Basic $0.395/h + 2 IPs) plus flow-log processing (cents); idle: firewall, its IPs, APP01 | None for the network; Sentinel trial for the alarm | 2 | Ch 2, 16; a DC day; with N03 and N05 | BUILT, mocks |
| [N02](N02-private-endpoints-and-private-dns.md) | Vault and evidence store on private endpoints, public access off, a proof from inside and outside | Auditors ask whether the vault and the evidence store are really private; a script answers, not a screenshot | Under $0.05 if undone the same day; idle: endpoint $0.01/h ($7.30 a month) + $0.50 a month zone | None | 1 | Ch 15; DC01 running; not on a D03 or C02 day | BUILT, mocks |
| [N03](N03-publish-an-app-with-application-proxy.md) | Internal IIS app published by Entra application proxy: pre-authentication, CA070, Kerberos SSO, outbound-only connector; APP01 in the Tier 1 OU | Clinicians reach an internal app from anywhere without a VPN or an inbound port | About $1 (APP01, Bastion 1 h); idle: APP01 | Entra ID P1/P2: yes (M365 E5 trial) | 2.5 | N01 step 1; ch 2, 7, 11 | BUILT, mocks |
| [N04](N04-identity-based-network-access-private-access.md) | One Private Access app segment behind CA071 (MFA + compliant device), tested from a device outside the lab network; VPN vs ZTNA table | One app, not the whole network, for a remote user on a compliant device | About $0.05 an hour (APP01); the test device is chapter 32's VirtualBox VM ($0); idle: APP01 | Entra Private Access or Entra Suite ($12/user/month): **no** planned trial covers it; an Entra Suite trial exists (length not stated) | 1.5 | N03; chapter 32's device; an Entra Suite trial | DESIGNED (CA071 BUILT); low value for its cost |
| [N05](N05-point-to-site-vpn-with-entra-sign-in.md) | P2S VPN on VpnGw1AZ, OpenVPN, Entra ID sign-in, CA072, firewall in the path | Remote staff still use a VPN; Conditional Access must apply to the tunnel | About $1.20 for a 6-hour hub day (gateway $0.21/h, built inside N01's apply); idle: gateway + IP | Entra ID P1 for CA072: yes | 1.5 | N01 step 1 (with `enable_net_vpn`) | BUILT, mocks |
| [N06](N06-tier0-admin-path-bastion-only.md) | DC01 management ports from Bastion only (NSG), proven from another VNet host (the Intune PC), why not JIT; the core alarm agrees with Bastion | Tier 0 admin paths are the core of privileged access: one way in, recorded | Free inside chapter 10's Bastion hour, plus the Intune PC for about 30 min (cents); idle: nothing new | None (JIT would need Defender for Servers P2) | 1.5 | Ch 10, 16; the Intune PC | BUILT, mocks |
| [N07](N07-hybrid-dns-and-certificates.md) | Hybrid DNS both ways (free forwarder, optional paid resolver), AD CS certificate on the site, expiry check that fails first | Expired certificates and DNS cause real identity outages | About $0.60 with the optional resolver (1 h), $0 without; idle: resolver $0.49/h | None | 2 | N03 (same day); AD CS on DC01 | BUILT, mocks; the resolver part is low value for its cost |
| [N08](N08-aws-network-isolation.md) | Session Manager VPC with no route out, empty default group, live verifier with a hand-added-route negative control | The cloud admin path on AWS is isolated, not unmanageable | About $0.10 extra, real money; idle: chapter 12's 4 endpoints (real money) until chapter 12's clean-up | None | 1 | Ch 12 | BUILT, mocks |

## Ranking by value to the hospital's identity programme

1. **N06 Tier 0 admin path.** Pure privileged access, nearly free, and it closes a real gap (any VNet host could open RDP to DC01).
2. **N03 Application proxy.** An identity project end to end: pre-authentication, Conditional Access, Kerberos delegation, outbound-only network, a Tier 1 server. Covered by the E5 trial.
3. **N01 Hub firewall.** The network every Azure landing zone assumes; the expensive one, so one tight hub day.
4. **N05 VPN with Entra sign-in.** Both generations of remote access with Conditional Access on each.
5. **N02 Private endpoints.** Short, cheap, and the proof script answers a common audit question.
6. **N07 DNS and certificates.** Operations value: the outages nobody plans for. Skip the resolver.
7. **N08 AWS isolation.** Quick, cheap, and reuses work already run on real AWS.
8. **N04 Private Access.** It needs a licence no planned trial covers; keep the talk track even if it never runs.
