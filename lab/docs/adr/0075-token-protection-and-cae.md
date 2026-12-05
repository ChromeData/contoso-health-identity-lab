# ADR 0075: Tokens that are harder to steal (token protection and continuous access evaluation)

- **Status:** BUILT. Token protection: the lab's existing CA011 pilot (`post-apply/Set-TokenProtectionPolicy.ps1`, report-only, never applied). CAE: `lab/scripts/powershell/tokens/Measure-CaeRevocation.ps1` (Pester). Never run. Backlog chapter D06.
- **Date:** 2026-12-05 (amended 2026-12-05 after review 2: see the amendment below)
- **Scope:** Contoso Health lab scenario. Not a real employer.

## Context

MFA happens once; the token it produces is then used for hours. Infostealers
and adversary-in-the-middle kits copy that token and replay it (risk
register R03). Two Microsoft controls work on the token, not the sign-in:

**Token protection** (Learn, "How Token Protection Enhances Conditional
Access Policies", updated 2026-08-20; Windows deployment guide, updated
2026-11-02):
- a Conditional Access session control: only device-bound sign-in session
  tokens (the PRT) are accepted, so a copied token fails elsewhere;
- licence: "Microsoft Entra ID P1";
- native apps only (Outlook, Teams, OneDrive, Office, and others); browser
  apps only in preview, for Azure Resource Manager;
- resources: Exchange Online, SharePoint Online, Teams (plus AVD and
  Windows 365 on Windows);
- devices: Windows 10+ Entra joined, hybrid joined or registered; not
  bulk-enrolled devices, not Entra-joined Azure VMs that use the Entra login
  extension, not self-deploying Autopilot;
- sign-in log: "Token Protection - Sign In Session" (Bound / Unbound) and
  status codes 1002, 1003, 1005, 1006, 1008; Log Analytics column
  `TokenProtectionStatusDetails`.

**Continuous access evaluation (CAE)** (Learn, updated 2026-09-22):
- critical events (user deleted or disabled, password change, MFA enabled,
  refresh tokens revoked, high user risk) "doesn't rely on Conditional
  Access policies so it's available in any tenant";
- "latency of up to 15 minutes might be observed because of event
  propagation time; however, IP locations policy enforcement is instant";
- works for Exchange, SharePoint, Teams; Outlook web and desktop and most
  Office clients support the claim challenge;
- CAE tokens live up to 28 hours, because revocation drives them;
- not for guest users.

## Options considered

1. **Pilot token protection in report-only, prove CAE with a timed disable
   (chosen).**
2. **Shorter token lifetimes.** Microsoft tried it: worse experience, no
   real gain (Learn, CAE overview).
3. **Enforce token protection for everyone.** Breaks unsupported clients;
   Microsoft says pilot first.

## Decision

1. Token protection stays the existing CA011 (one owner, one number):
   pilot group CA005-Pilot-CompliantDevice, Exchange, SharePoint, Teams,
   Windows, mobile and desktop clients, report-only. This chapter adds the
   evidence: the sign-in log fields above for each pilot request, and the
   Log Analytics query from the deployment guide (code 1003 count).
2. Learn's companion advice is adopted as design, not built here: block
   unknown platforms and require compliance for known ones, or an attacker
   replays from a platform the policy does not cover.
3. CAE: no policy change (it is on by default for new tenants). The test:
   a plain test user signed in to Outlook on the web, disabled in the
   portal, timed to the first refusal. Pass is at most 15 minutes.
   `Measure-CaeRevocation.ps1` reads T0 from the audit log and the first
   error 50057 from the sign-in log.

## Consequences

- **Needs a Windows device** for token protection: the device-compliance
  chapter's device (decided by chapter 32: the Windows 11 evaluation VM in
  VirtualBox on the owner's PC, see the amendment). If that device is an Entra-joined Azure VM made with the
  Entra login extension, Learn lists it as unsupported (status 1003). Then
  the honest result is "Unbound, 1003", and the chapter says so.
- **Licences:** token protection needs P1; CAE critical events need none.
  Both are in the E5 trial.
- **Cost:** $0 for the controls; the device costs what its chapter states.
- **What the CAE test does not prove:** IP-based enforcement (needs a named
  location and a second network), and guest accounts (not supported).

## How it is measured

| Measure | Source | Target |
|---|---|---|
| Pilot request from the device: "Token Protection - Sign In Session" = Bound | Sign-in log | fill after running |
| A browser request in the same window: Unbound, report-only "would fail" | Sign-in log, Report-only tab | fill after running |
| CAE: minutes from disable to first refusal | `Measure-CaeRevocation.ps1`, screen recording | at most 15 |

## Amendment 2026-12-05: the device, and how D06 relates to chapter 32 (review 2)

- The device is chapter 32's Windows 11 evaluation VM in VirtualBox: Entra
  joined and Intune enrolled, not an Azure VM made with the login
  extension, so the "unsupported, 1003" case should not apply. Check on
  the day; if it does, the honest result is still "Unbound, 1003".
- D06 uses the same device and the same report-only style as chapter 32.
  Run it on chapter 32's day, after chapter 32, so the device is built and
  compliant once. The backlog README links the two.

## Revisit trigger

- Token protection for browser apps leaves preview, or covers the admin
  portals.

## Evidence

- `lab/scripts/powershell/post-apply/Set-TokenProtectionPolicy.ps1` (CA011, existing)
- `lab/scripts/powershell/tokens/Measure-CaeRevocation.ps1`
- Runbook: `demo/walkdown/backlog/D06-tokens-that-are-harder-to-steal.md`

## Sources (read 2026-12-05)

- https://learn.microsoft.com/en-us/entra/identity/conditional-access/concept-token-protection
- https://learn.microsoft.com/en-us/entra/identity/conditional-access/deployment-guide-token-protection-windows
- https://learn.microsoft.com/en-us/entra/identity/conditional-access/concept-continuous-access-evaluation
- https://learn.microsoft.com/en-us/entra/identity/conditional-access/howto-continuous-access-evaluation-troubleshoot ("Is CAE Token" filter; updated 2026-07-02)
