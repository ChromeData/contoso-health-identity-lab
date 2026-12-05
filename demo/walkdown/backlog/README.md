# The backlog: 25 optional chapters

These chapters are **not** in the 30-day core run ([RUN-PLAN](../RUN-PLAN.md)) and not in its $30 money guard. Run them when you get to them, one at a time. Each one has a runbook, a decision record, code behind a flag that is off, and tests with mocks. The cost, the licence and every sign-up are at the top of each runbook.

**Status of every row: prepared, not run.** BUILT means the offline checks pass and nothing was applied. RAN · harness means a local run with no tenant, with its record in the repository (the lab's own status words, [ADR README](../../../lab/docs/adr/README.md), rules 1 and 3). Nothing here touched a tenant or a cloud account. On the docs branch, the backlog's Terraform (modules, flags, the `external-id` and `gcp` roots) arrives with the Terraform pull request on Day 0.

Prices: the Azure retail prices API (eastus2) and the vendors' pages, read on 2026-12-05. Read them again before you run a chapter. Tickets for all 25: [`jira-tickets-backlog.csv`](jira-tickets-backlog.csv) (same columns as the core file; import it into Jira project `KAN` when you start the backlog).

**How a chapter sets its values.** The plan and the apply run on GitHub, so a `TF_VAR_` set on the PC never reaches them. Flags and non-secret values go in `lab/terraform/envs/dev/lab.tfvars` in the chapter's pull request, and come out again in its undo pull request. The operator's IP is never in a pull request: it is the pipeline config vault secret `tf-operator-ip-ranges` (`lab/scripts/operator/set-pipeline-config.sh`, stdin only). D03, C02 and N02 use it that way.

| # | Chapter | What it shows | Cost for one session; what bills while idle | Licence; does a trial cover it? | Needs first | Status |
|---|---|---|---|---|---|---|
| [N01](N01-hub-firewall-and-flow-logs.md) | Hub and spoke with a firewall | Hub network, Azure Firewall with allow rules only, forced routes, flow logs, one alarm; DC01's monitoring kept on | About $1 (Firewall Basic $0.395 an hour and 2 IPs) plus flow-log processing (cents); idle: the firewall, its IPs, APP01 | None for the network; the Sentinel trial for the alarm | Chapters 2 and 16; a DC day; **with N03 and N05** | BUILT |
| [N02](N02-private-endpoints-and-private-dns.md) | Private access to platform services | The vault and the evidence store on private endpoints, public access off, a proof from inside and outside | Under $0.05 if undone the same day; idle: the endpoint, $0.01 an hour ($7.30 a month), and its zone $0.50 a month | None | Chapter 15; DC01 running; not on a D03 or C02 day | BUILT |
| [N03](N03-publish-an-app-with-application-proxy.md) | Publish an internal app without a VPN | An internal IIS app behind Entra application proxy: pre-authentication, CA070, Kerberos SSO; APP01 a Tier 1 server | About $1 (APP01, 1 Bastion hour); idle: APP01 | Entra ID P1/P2: yes (M365 E5 trial) | N01 step 1; chapters 2, 7 and 11 | BUILT |
| [N04](N04-identity-based-network-access-private-access.md) | Identity-based network access | One Private Access app segment behind CA071, tested from a device outside the lab network; a VPN against ZTNA table | About $0.05 an hour (APP01); the device is chapter 32's VirtualBox VM ($0); idle: APP01 | Entra Private Access or Entra Suite ($12 a user a month): **no planned trial covers it**; **sign-up:** an Entra Suite trial | N03; chapter 32's device | DESIGNED (CA071 BUILT) |
| [N05](N05-point-to-site-vpn-with-entra-sign-in.md) | Remote access the classic way | Point-to-site VPN with Entra ID sign-in, CA072, the firewall in the path | About $1.20 for a 6-hour hub day (gateway $0.21 an hour, built inside N01's apply); idle: the gateway and its IP | Entra ID P1 for CA072: yes | N01 step 1 | BUILT |
| [N06](N06-tier0-admin-path-bastion-only.md) | The admin path to Tier 0 | DC01's management ports from Bastion only (NSG), proven from the Intune PC; the core alarm agrees with Bastion; why not JIT | Free inside chapter 10's Bastion hour, plus the Intune PC for about 30 minutes (cents); nothing new idles | None | Chapters 10 and 16; the Intune PC | BUILT |
| [N07](N07-hybrid-dns-and-certificates.md) | Name resolution and certificates | Hybrid DNS both ways, an AD CS certificate on the site, an expiry check that fails first | $0, or about $0.60 with the optional resolver (1 hour); idle: the resolver, $0.49 an hour | None | N03 (the same hub day); AD CS on DC01 | BUILT |
| [N08](N08-aws-network-isolation.md) | The AWS side: network isolation | The Session Manager network with no route out, and a live verifier with a negative control | About $0.10, real money (the AWS account has no credit); idle: chapter 12's 4 endpoints, real money, until chapter 12's clean-up | None | Chapter 12 | BUILT |
| [D01](D01-customer-identity.md) | Customer identity (the patient portal) | A separate External ID tenant for patients: email one-time passcode sign-up, a custom attribute, branding, an OIDC app | $0 (first 50,000 monthly users free); nothing idle | External ID, billed by monthly users through a linked subscription; free at this size | An Azure subscription | BUILT |
| [D02](D02-certificate-based-sign-in.md) | Certificate-based sign-in | Entra certificate sign-in with the lab's AD CS: trust store, CRL on the internet, binding, CA012 for a pilot group, a revocation test with a 1-hour CRL | DC01 hours and under $0.01 storage | Certificate sign-in is free; CA012 needs P1: E5 trial | DC01, chapter 2, a synced pilot user | BUILT |
| [D03](D03-linux-in-the-same-identity-system.md) | Linux in the same identity system | SSH to Ubuntu with Entra ID, sudo only through PIM, an alarm on a local account; the lab's one public management port, from your IP only | About $0.11 for 3 hours; stopped: disk and IP, about $0.17 a day, until the undo PR | PIM for Azure resources: P2, E5 trial | Chapters 7, 9 and 16; your IP in the pipeline config vault | BUILT |
| [D04](D04-windows-sign-in-without-passwords.md) | Windows sign-in without passwords | Windows Hello for Business with cloud Kerberos trust: PIN sign-in shown, the ticket to an on-premises share explained | DC01 hours; the device $0 | Intune for the policy: E5 trial | DC01, chapter 32's device, Intune | BUILT |
| [D05](D05-your-own-provisioning-endpoint.md) | Your own provisioning endpoint | A SCIM 2.0 service (Microsoft's reference code) on Container Apps, provisioned as a non-gallery app | $0 if deleted the same day; one replica runs all the time and bills after about 8 days a month | Provisioning: Entra ID P1/P2: E5 trial | Chapter 7, a GHCR account | BUILT (the container test was reported 10 of 10, but no record was kept) |
| [D06](D06-tokens-that-are-harder-to-steal.md) | Tokens that are harder to steal | Token protection (the existing CA011 pilot, report-only) and a timed continuous access evaluation test | $0 | Token protection: P1 | Chapter 32 (its device), a mailbox; **with chapter 32** | BUILT |
| [D07](D07-third-party-app-permissions.md) | Third-party app permissions | A review of every app grant, an alarm on user consent to a new app, the admin-consent request flow | $0 | None for the script and the rule; app governance needs Defender for Cloud Apps (check the E5 trial) | Chapters 14 and 16; a verified-publisher app the tenant has not seen | BUILT |
| [D08](D08-recovering-identity-after-a-disaster.md) | Recovering identity after a disaster | Three timed drills: an Entra restore, a deleted CA policy restored, an AD Recycle Bin restore; an alarm on hard deletes | $0 and DC01 hours for drill 3 | None | Chapters 7, 16, 19 and 35; DC01 | BUILT |
| [D09](D09-reviewing-attack-paths-in-active-directory.md) | Reviewing the attack paths in Active Directory | A BloodHound CE review of the lab domain, every path to Tier 0 classified, unintended ones fixed, a new scan | DC01 hours and cents of throwaway storage; the tools are free | None | Chapters 11 and 31, DC01, Docker; not on the hub day | BUILT |
| [C01](C01-kubernetes-and-identity.md) | Kubernetes and identity | Entra groups give cluster access; cluster admin only after a PIM activation; workloads with no secret | kind: $0. AKS: about $0.25 a session; the node, disk, load balancer and IP bill while the cluster exists | PIM for Groups: P2 or ID Governance: E5 trial | Day 1 of a run, chapter 9 | RAN · harness (kind, synthetic ids, 12 of 12); BUILT for AKS |
| [C02](C02-databases-without-passwords.md) | A database with no passwords | Azure SQL that refuses every password; the app by managed identity; the DBA through PIM | About $0.01; nothing bills idle (auto-pause) | PIM: P2, E5 trial; SQL Entra sign-in needs no licence | Day 1; your IP in the pipeline config vault | BUILT |
| [C03](C03-a-third-cloud-federated.md) | A third cloud, federated | Google Cloud console sign-in with Entra, BigQuery roles by Entra group, a pipeline with no key | $0 inside the Free Tier | A Google billing account (**a card**) and Cloud Identity Free (a DNS wait); P2 for the PIM group: E5 trial | Day 1, the domain, the Google sign-ups, the state container | BUILT |
| [C04](C04-rules-on-the-plan.md) | Rules on the plan | conftest refuses a plan that drops break-glass, adds standing privilege or makes storage public (D02's CRL is a reviewed exception); SBOM and signed provenance | $0 | None | Chapters 19 and 20 | RAN · harness (27 of 27 and the positive control); BUILT for the workflow |
| [C05](C05-the-pipeline-on-gitlab-and-azure-devops.md) | The same pipeline on GitLab CI and Azure DevOps | The plan job on two more CI systems, with the same no-secret sign-in to Azure | $0 (free minutes; a self-hosted Azure DevOps agent in WSL) | None. **Sign-ups:** a GitLab.com account (a phone or card check is possible, $0) and an Azure DevOps organization | C04, the bootstrap | RAN · harness (the GitLab rules job); BUILT for the rest |
| [C06](C06-seeing-the-identity-system-work.md) | Seeing the identity system work | One workbook (hire to account, leaver to disabled, standing admins, reviews, alarms) and an alarm on a missed target | About $0.02; $0.60 a month while 2 alerts exist | Provisioning log export: P1, E5 trial | A hire, a leaver, a KPI snapshot; **before C07** | BUILT |
| [C07](C07-measured-recovery.md) | Measured recovery | The sync agent stops: time to detect and time to recover, with and without the new alarm | About $1.20 (DC01 hours); $0.50 a month for the alert | P1, E5 trial | A DC day, chapters 1 and 2; **after C06** | BUILT |
| [C08](C08-secrets-that-rotate-themselves.md) | A secret that rotates itself | A Key Vault near-expiry event rotates an app secret; the old one survives a failed rotation; an alarm | About $0.05; $0.50 a month for the alert, cents for storage | None | Day 0 of a run, C06's action group; works with chapter 34's Deny | BUILT |

## What bills while idle (the end-of-day checklist)

Delete each of these the same day, or know what it costs while it stays:

| Item | Rate while it exists | Check |
|---|---|---|
| N01's firewall and its 2 IPs | $0.405 an hour | Azure portal > Firewalls: none |
| N05's VPN gateway and its IP | $0.215 an hour | Virtual network gateways: none |
| N07's DNS resolver (optional) | $0.49 an hour | `terraform output net_billing_while_idle` is `[]` |
| N01's APP01 | $0.0496 an hour running; its disk while deallocated | the same output |
| N01's flow-log storage and traffic analytics | cents a day | the same output |
| N02's private endpoint and zone | $0.01 an hour ($7.30 a month) + $0.50 a month | the same output; Private endpoints: only the vault's own |
| D03's VM, stopped | disk and IP, about $0.17 a day | Virtual machines: no `vm-lnx01` |
| D05's Container App | one replica always on: free for about 8 days a month, then billed | Container Apps: none |
| C01's AKS cluster (path B) | about $0.07 an hour | Resource groups: no `rg-identity-lab-aks` |
| N08's 4 AWS interface endpoints (chapter 12's) | $0.04 an hour, real money | AWS VPC > Endpoints: none after chapter 12's clean-up |
| The log alerts of C06 (2), C07 and C08 | $0.50 each a month | Monitor > Alerts > Alert rules, or keep them on purpose |

**DC days.** N01, N02, N03, N05, N06, N07, D02, D04, D08 (drill 3), D09 and C07 need DC01. DC01 bills only while it runs: do them on a DC day.

**Run together, in this order.** N01, N03 and N05 (one hub pull request builds all three; N07 and N04 follow on the same day). C06, then C07. Chapter 32, then D06 (same device). D08 after core chapter 35 (drill 2 is chapter 35's). D09 after core chapter 31.

**Conditional Access numbers.** CA012 (D02), CA070, CA071, CA072 (N03 to N05). The ranges are in [the design principles](../../../lab/docs/standards/conditional-access-design-principles.md), section 4.

## Which to run first

Review 2 (2026-12-05) ranked the eight chapters that add the most to the hospital's identity and privileged-access story, for the time and money they take:

1. **N06** The admin path to Tier 0: pure privileged access, and free.
2. **D03** Linux with Entra and PIM sudo: no SSH keys, sudo only after an activation.
3. **C04** Rules on the plan: $0, and identity controls as code that stop a bad change.
4. **C08** A secret that rotates itself: non-human identity, compared honestly with a password manager and core chapter 31.
5. **D09** The BloodHound review: the core of Tier-0 work, now written against chapters 2 and 31.
6. **N03** Application proxy with Kerberos delegation: an identity project end to end.
7. **C01** Kubernetes with PIM: the kind path is free.
8. **C02** SQL with no passwords: short, cheap, a clean proof.

**Do last** (each is correct and runnable, but gives less for what it costs; the reviewer suggested cutting or merging them, and the chapters stay so that you can choose):

- **N04** Private Access: a licence no planned trial covers. Keep the talk track even if it never runs.
- **D04** Windows Hello: half of its proof is explained, not shown, because chapter 32's device cannot reach DC01.
- **C05** GitLab and Azure DevOps: two sign-ups for the plan job only.
- **N07** DNS and certificates: skip the $180-a-month resolver; the certificate expiry check is the part worth recording.
- Merges the reviewer suggested, done here as links instead: C06 runs right before C07; N01, N03 and N05 share one hub day; D08's CA drill is core chapter 35; D06 runs with chapter 32.

**Detail for each area:** the ranking by value, the merge and split choices and the offline test commands are in [INDEX-net](INDEX-net.md) (with [NETWORK-OVERVIEW](NETWORK-OVERVIEW.md)), [INDEX-iddepth](INDEX-iddepth.md) and [INDEX-cloud](INDEX-cloud.md).
