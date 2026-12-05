# D06. Tokens that are harder to steal

Backlog · 1 h 30 min · cost: $0 (chapter 32's VirtualBox VM) · no DC01 · **run it with chapter 32, after it** (same device, same report-only style)

## Ticket (open it first)

- **Summary:** D06: token protection pilot (report-only) and a timed CAE revocation test
- **Priority:** Medium
- **Request:** Show that a stolen token is worth less: device-bound session tokens for the pilot group, and a disabled user losing Microsoft 365 access within Microsoft's documented time.
- **Done when:** The sign-in log shows "Token Protection - Sign In Session" for pilot requests, and a disabled test user is refused within 15 minutes.

## Must already exist

Chapter 7 (CA in report-only). Chapter 32 done: its Windows 11 VM in VirtualBox is the pilot device, Entra joined and compliant, and its user is in the CA011 pilot group. A mailbox for a plain test user (E5 trial).

## Steps

1. [PC] `Set-TokenProtectionPolicy.ps1` (plan), then `-Apply`. → CA011 exists, report-only, pilot group, Exchange/SharePoint/Teams, Windows. **LIVE**
2. [Device] As a pilot user, open Outlook (desktop) and Teams. **LIVE**
3. [PC] Entra ID > Monitoring & health > Sign-in logs > Non-interactive > the pilot user > Basic info. → "Token Protection - Sign In Session": Bound (or Unbound with a status code). Report-only tab: CA011 result. **LIVE**
4. [PC] Log Analytics: the deployment guide's query for code 1003. → The count (0 is the goal). **LIVE**
5. [PC] In a private browser window, sign the test user in to Outlook on the web. Sign-in logs > filter "Is CAE Token" = Yes. → A CAE row. **LIVE**
6. [PC] Start the screen recording. Entra admin center > Users > the test user > Edit properties > Account enabled: off > Save. Note the clock. **LIVE**
7. [PC] Run `Measure-CaeRevocation.ps1 -UserPrincipalName <test user>`. Refresh the mailbox every minute. **LIVE**
8. [PC] When the mailbox signs out, note the time; the script prints the first refusal (error 50057). → Verdict PASS (at most 15 minutes). **LIVE**

## Say this (in your own words)

- Token protection accepts only tokens bound to the device, so a copied token fails on another machine; it needs Entra ID P1 and covers native apps. (Learn, "Token Protection deployment guide - Windows", read 2026-12-05)
- CAE critical events, such as a disabled account, work in any tenant, with up to 15 minutes of delay. (Learn, "Continuous access evaluation")
- I enforce nothing today: report-only first, because unsupported clients are blocked. (ADR 0075)

## If it goes wrong

- Status 1003 on the pilot device: unsupported registration type (for example an Entra-joined Azure VM made with the login extension). Record it; that is the honest result. (ADR 0075)
- No CAE row: the client did not ask for CAE. Use Outlook on the web or desktop, not a third-party mail app.
- The script finds no audit event: audit logs can lag 2-5 minutes. Run it again.

## Undo

Enable the test user again. `Set-TokenProtectionPolicy.ps1` leaves CA011 report-only; to remove it, delete CA011 in the portal (it is soft deleted for 30 days).
