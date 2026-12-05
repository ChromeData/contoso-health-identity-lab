# ADR 0066: Hybrid DNS through DC01's forwarder (resolver optional), and AD CS certificates that the lab checks before they expire

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** BUILT, tested with mocks and Pester (`modules/net-hub` `dns_resolver_enabled`; `lab/scripts/network/certs/`). Not run. The AD CS Enterprise Root CA and the DC's LDAPS certificate RAN in the first run (`lab/scripts/dc/02-Configure-Domain.ps1`). Backlog chapter N07.
- **Date:** 2026-12-05
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.

## Context

Two quiet dependencies of every identity system: names and certificates.

- **DNS.** DC01 is its own DNS server and forwards to Azure DNS (168.63.129.16), so it resolves `privatelink` zones (02-Configure-Domain.ps1). VMs in the VNet use Azure DNS and cannot resolve the AD domain unless they point at DC01. A real hybrid estate has on-premises DNS on one side and Azure private zones on the other.
- **Certificates.** The lab built an Enterprise Root CA on DC01 (5 years) and the DC autoenrolled a certificate for LDAPS. Nothing in the lab watches either expiry date. No dedicated ADR covers the CA; the build is in 02-Configure-Domain.ps1.

## Options considered (DNS)

1. **DC01 as DNS for the VNet, forwarder to 168.63.129.16.** Free. Already built. One server is a single point of failure.
2. **Azure DNS Private Resolver**: an inbound endpoint (on-premises DNS sends `privatelink` names to it) and an outbound endpoint with a ruleset (Azure sends the AD domain to DC01). $180 a month per endpoint, prorated to the hour.
3. **A DNS VM pair in the hub.** More to patch; no lab value over option 2.

## Options considered (certificates)

1. **Trust autoenrollment.** It renews at a share of the lifetime, but nobody sees a failure until LDAPS stops.
2. **A script that reads every certificate a server depends on and fails at 30 days**, run on DC01 and APP01, scheduled before the renewal window.
3. **Key Vault certificates with auto-renewal.** Good for public certificates; the lab's internal CA is AD CS, which Key Vault cannot issue from.

## Decision

- DNS: **option 1 is the lab default** (free); **option 2 is built behind `dns_resolver_enabled`** for one session, to show both directions of hybrid DNS and what they cost.
- Certificates: **option 2**. `Get-CertificateExpiry.ps1` lists LocalMachine\My and, on the CA, the CA certificate, with days left and a state (OK, WARN at 30 days, CRITICAL at 7, EXPIRED). Exit 1 on anything but OK. The CA certificate uses 365/90 days.
- APP01's internal site gets an AD CS certificate (`Request-InternalSiteCertificate.ps1`, WebServer template, enrol right granted to APP01$), and the published app moves to an https internal URL with back-end certificate validation on.
- To show an expiry on camera in one session: a duplicated template with a short lifetime, never a changed clock.

## Consequences

- What breaks when each certificate expires (the runbook's say-this list): DC01's LDAPS certificate - every LDAPS bind fails the TLS handshake; APP01's web certificate - application proxy refuses the back end and users see the connector's error page; the root CA - everything it issued stops validating at once.
- The resolver bills about $0.49 an hour (two endpoints). Off the same day.
- Learn: VNet flow logs do not support Azure DNS Private Resolver. The resolver's traffic is not in the N01 flow logs.
- Not confirmed: the dsacls right name "Enroll" for the template ACE, and the WebServer template's default lifetime. Check on the day in certtmpl.msc.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| A VNet VM resolves `dc01.<domain>` through the ruleset | `Resolve-DnsName` on APP01 with Azure DNS | 10.42.2.4 |
| DC01 resolves `<vault>.vault.azure.net` through the inbound endpoint | conditional forwarder, `Resolve-DnsName` | 10.42.1.x |
| Expiry check | `Get-CertificateExpiry.ps1` output | every row OK; a short-lived test certificate shows WARN or CRITICAL |

## Revisit trigger

A second domain controller (then DNS is redundant without a resolver), a public certificate need, or an AD CS hardening chapter (ESC1-ESC8 template review).

## Sources (read 2026-12-05)

- Azure retail price API: Azure DNS Private Resolver inbound endpoint $180, outbound endpoint $180, forwarding ruleset $2.50 (per month); the DNS pricing page says they are "prorated to hours if discontinued earlier".
- Learn, "Virtual network flow logs" (ms.date 2026-02-10): Azure DNS Private Resolver is an incompatible service.
- `lab/scripts/dc/02-Configure-Domain.ps1` (Enterprise Root CA, 5 years, SHA256, autoenrollment; DNS forwarder 168.63.129.16).
