# N07. Name resolution and certificates

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Hub day, last (after N03: APP01 must still exist) · 2 h · cost: DNS private resolver about $0.49 an hour (2 endpoints at $180 a month each, prorated) for about 1 hour; APP01 and DC01 running. About $0.60. The certificate part is free.

**Value for the cost:** the resolver (steps 2, 3 and 8) is the expensive part and adds little to the identity story: DC01's own forwarder (step 1) does the same job for free in a one-DC lab. Skip those three steps if you want; the certificate part (steps 4 to 7, the expiry check that fails first) is the part worth recording.

## Ticket (open it first)

- **Summary:** N07: hybrid DNS both ways; AD CS certificate on the internal site; an expiry check that fails before the outage
- **Priority:** Medium
- **Request:** Show how names resolve between AD and Azure, and put an AD CS certificate on the internal site. Show what breaks when a certificate expires and how the lab notices first.
- **Done when:** each direction of DNS resolves; the site serves the AD CS certificate; `Get-CertificateExpiry.ps1` reports every certificate with its days left and fails on a short-lived one.

## Must already exist

N03 (APP01 joined, app published). DC01 running with AD CS (02-Configure-Domain.ps1). An owner-opened write session (run command).

## Steps

1. [PC, WSL] Run command on DC01: `Get-DnsServerForwarder`. → 168.63.129.16. Say: DC01 already resolves Azure private zones this way, for free. **LIVE**
2. [PC, WSL] Optional (bills). PR: `enable_net_dns_resolver = true`, `net_ad_domain_name = "<AD domain>"`. Start a timer. → Resolver, two endpoints, a ruleset sending the AD domain to 10.42.2.4. **LIVE**
3. [PC, WSL] Optional, with step 2. Run command on DC01: `Add-DnsServerConditionalForwarderZone -Name privatelink.vaultcore.azure.net -MasterServers <output dns_inbound_endpoint_ip>`, then `Resolve-DnsName kv-idlab-<suffix>.vault.azure.net`. → 10.42.1.x through the inbound endpoint. **LIVE**
4. [PC, WSL] Run command on DC01 and APP01: `lab/scripts/network/certs/Get-CertificateExpiry.ps1`. → One JSON line per certificate: DC01's LDAPS certificate, the root CA (5 years), days left. **LIVE**
5. [PC, WSL] Run command on APP01: `lab/scripts/network/certs/Request-InternalSiteCertificate.ps1 -DomainName <AD domain>`. → Issued; bound to 443. **LIVE**
6. [PC] Entra ID > Enterprise apps > Clinical Handbook > Application proxy: Internal URL `https://app01.<domain>/`, Validate Backend TLS Certificate: on. Open the external URL. → The page still loads. **LIVE**
7. [PC] Show the failure safely: on DC01, certtmpl.msc > WebServer > Duplicate Template, validity 1 day, publish it; enrol a second certificate with it on APP01. Run `Get-CertificateExpiry.ps1`. → That row is CRITICAL; exit 1. Check on the day: whether the template allows 1 day. **LIVE**
8. [PC, WSL] Only if step 2 ran: PR `enable_net_dns_resolver = false` (or let the end-of-day PR in N01's Undo do it). Remove the conditional forwarder. **LIVE**

## Say this (in your own words)

- When DC01's LDAPS certificate expires, every LDAPS bind fails the TLS handshake; when the root CA expires, everything it issued stops at once. (ADR 0066)
- The lab notices first because the expiry check runs on each server and fails at 30 days, before autoenrollment's renewal would be too late. (ADR 0066, `Get-CertificateExpiry.ps1`)
- The resolver costs $180 a month per endpoint; DC01's own forwarder does the same job for free in a lab with one domain controller. (Azure retail price API, 2026-12-05; ADR 0066)

## If it goes wrong

- Enrolment is "Denied": APP01$ lacks Enroll on WebServer. Re-run `10-Prepare-App01-OnDc.ps1` and read its `enroll` field; or certtmpl.msc > WebServer > Security.
- The external URL fails after step 6: the connector does not trust the root yet. APP01 is domain-joined, so it gets the root by Group Policy; run `gpupdate /force` and `certutil -pulse` on APP01.

## Undo and stop billing

Step 8. Delete the short-lived template and certificate. Internal URL may stay https. `terraform output net_billing_while_idle` must not list the resolver.
