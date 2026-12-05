# ADR 0063: Microsoft Entra Private Access for one app segment, compared with a VPN

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** DESIGNED; CA071 BUILT, tested with mocks (`modules/net-access-policies`). The Private Access set-up is portal steps in runbook N04 (no Terraform resource exists for it in the azuread provider). Not run. **Needs a licence no planned trial covers.** Backlog chapter N04. Amends the Global Secure Access row of ADR 0011.
- **Date:** 2026-12-05 (amended 2026-12-05 after review 2: see the amendment below)
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.

## Context

ADR 0011 (2026-10-20) left Global Secure Access out: "There are no published on-prem apps for remote clinicians." Chapter N03 publishes one, and N05 builds a VPN.
That makes the revisit trigger true: "A VPN replacement project, or on-prem clinical apps that need remote access without the network being exposed."
Microsoft Entra Private Access is Microsoft's zero-trust network access (ZTNA). It uses the same private network connector as application proxy, reaches any TCP or UDP port, and puts a Conditional Access decision on each app segment.

## What it is today (Learn, read 2026-12-05)

- **Global Secure Access** is the name for Microsoft Entra Internet Access and Microsoft Entra Private Access, Microsoft's Security Service Edge. Both are generally available.
- **Licences:** Private Access and Internet Access "are included in the Microsoft Entra Suite license and standalone". Users also need Entra ID P1 or P2. "Internet Access for Microsoft services" (the Microsoft traffic profile) is included in Entra ID P1 or P2.
- **What the trials cover:** the lab's planned trials are M365 E5 (Entra ID P2), Intune and Entra ID Governance. **None of them includes Private Access.** The Microsoft traffic profile alone is covered by P1/P2, but it does not reach a private app.
- **Trial:** Learn has a "Try Microsoft Entra Suite for free" guide; its prerequisite is Entra ID P1 (or a package that includes it, such as E5). The pricing page shows "Try for free" next to Entra Suite. It does not state the length or the number of users: check on the day in Microsoft 365 admin center > Billing > Purchase services.
- **Price if bought:** Entra Suite $12.00 per user per month, paid yearly. The pricing page also lists "Microsoft Entra Global Secure Access" at $10.00. The standalone Private Access price ($5.00 in search results) was NOT on the page read today: check on the day.

## Options considered

1. **Leave it out** (ADR 0011). The VPN-versus-ZTNA question is the one the hospital's architects ask after N03 and N05.
2. **Prepare it, price it, run it only inside an Entra Suite trial** that starts in the same 30-day window as the E5 trial.
3. **Buy one Entra Suite licence for a year** ($144). Out of proportion for one chapter.

## Decision

Option 2.

- One app segment: APP01 on TCP 443 (the same Clinical Handbook site) as a per-app Private Access application, connector group with the APP01 connector.
- **CA071**: MFA strength AND a compliant device, app group only, break-glass excluded, report-only first. A stolen password plus an MFA prompt on an unmanaged laptop does not reach the segment.
- The test device is the Intune PC (`modules/intune-vm`): Entra joined, compliant (CA005), with the Global Secure Access client. (Replaced by the amendment below: the Intune PC is inside the lab network.)
- The comparison the chapter ends on:

| | Point-to-site VPN (N05) | Private Access (N04) |
|---|---|---|
| What the user reaches | The whole address pool's routes (here: forced through the firewall) | One app segment (address + port) |
| Where policy runs | Once, at tunnel sign-in (CA072) | At each app segment (CA071), with device compliance |
| Inbound exposure | A public gateway IP on 443 | None: outbound-only connector |
| Cost while idle | Gateway $0.21 an hour | Licence per user per month; connector VM |
| Lateral movement after sign-in | Anything the routes and NSGs allow | Only the segment |

## Consequences

- The chapter cannot run in the planned trials. If no Entra Suite trial is available, it stays a prepared chapter with its price.
- An Entra Suite trial starts its own clock. Start it only on the day N04 runs, after N03 works.
- There is no azuread Terraform resource for Private Access apps. The app segment is portal steps; only CA071 is code.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| From the chapter 32 device (outside the lab network, client on, compliant), `https://app01.<domain>` loads; with the client off it does not | browser | the page with the user name; then no connection |
| From a non-compliant device, the same URL fails | Entra sign-in log, CA071 | blocked (once enforced) |
| Traffic is visible per user | Global Secure Access > Monitor > Traffic logs | rows for the segment |

## Amendment 2026-12-05: the test device must be outside the lab network (review 2)

- The Intune PC sits in a subnet of `vnet-identity-lab` with an empty NSG,
  so it reaches APP01 and DC01 directly, with or without Private Access.
  A test from it proves nothing. The test device is now the chapter 32
  VirtualBox VM on the owner's PC: Entra joined, Intune compliant, on the
  internet, with no route into the lab VNet. Runbook N04 first shows that
  it cannot reach APP01 without the client.
- CA071 stays report-only, so a non-compliant device is not blocked. The
  proof for that half is the sign-in log's report-only result ("would
  block"), not a refusal.
- The chapter needs a licence no planned trial covers, and its value for
  that cost is the lowest in the networking part: the backlog README lists
  it under "do last".

## Revisit trigger

Microsoft adds Private Access to an E5-class bundle or a trial the lab already uses; or the lab replaces N05's VPN.

## Sources (read 2026-12-05)

- Learn, "What is Global Secure Access?" (updated 2026-05-19), licensing overview and feature table. https://learn.microsoft.com/entra/global-secure-access/overview-what-is-global-secure-access
- Learn, "Try Microsoft Entra Suite for free" (updated 2026-04-09). https://learn.microsoft.com/entra/fundamentals/try-microsoft-entra-suite
- Microsoft Entra plans and pricing: Entra Suite $12.00, Entra ID P1 $7.00, P2 $10.00, ID Governance $7.00, "Global Secure Access" $10.00 user/month paid yearly. https://www.microsoft.com/security/business/microsoft-entra-pricing
- Learn, "How to configure connectors for Microsoft Entra Private Access" (ms.date 2026-05-26): connector minimum version 1.5.3417.0 for Private Access.
