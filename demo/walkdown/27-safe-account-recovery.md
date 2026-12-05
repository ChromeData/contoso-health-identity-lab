# 27. Safe account recovery at the help desk

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Day 18 · 1 h 30 min · cost: $0 (TAP: no plan named on its Learn page; AU-scoped roles: Entra ID P1; PIM: Entra ID P2; both in the E5 trial. ServiceNow personal developer instance: free. Verified ID and Face Check are not used.)

Status: built and tested with mocks, not run in a tenant ([ADR 0042](../../lab/docs/adr/0042-safe-account-recovery-at-the-help-desk.md)).

## Ticket (open it first)

- **Summary:** Ch27: a caller who lost every sign-in method gets a TAP only after a verified callback, from a 1-hour recovery role
- **Priority:** High
- **Request:** Run one honest recovery and two attacks on the help desk (a caller-supplied number, an admin target). Show what each one gets.
- **Done when:** The honest caller registers a new passkey with a one-time TAP; both attacks are refused; a TAP issued in the portal without the role raises a High alert.

## Must already exist

Chapters 9 (PIM, `enable_helpdesk_au_scoping`), 16 (Sentinel), 25 (`enable_identity_additions_detections = true`: the alarm of step 8 deploys with this chapter's PR). ServiceNow `dev467702` awake, with the fields in `lab/servicenow/helpdesk-recovery/fields.json`, the script include and the business rule pasted in (System Definition > Script Includes / Business Rules). Test user `nora.diaz` (a nurse), hired through HR on Day 3, with a mobile phone on her ServiceNow HR profile and one on her manager Grace Mwangi's (RUN-PLAN B23 and Day 3).

## Steps

1. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-27-recovery`: `enable_helpdesk_recovery = true`, `helpdesk_recovery_analyst_object_ids = { "adm-raj.patel" = "<id>" }`. → The plan adds `PIM-Helpdesk-Recovery`, Authentication Administrator at the AU scope, a 1-hour policy with ticket required, and the Sentinel rule "Sign-in method reset outside the help-desk procedure". **LIVE**
2. [PC] ServiceNow as Raj: new incident "Nora lost her phone", recovery level V2, callback source "caller_supplied" (the attacker's number). Set state Verified. → Refused: "The callback number must come from the HR record". **LIVE**
3. [PC] The same incident, done right: callback source HR record, the HR number, reached, manager confirmed on the manager's HR number, video, delivery manager. Set Verified. → Saved; the work note names the level and the verifier. **LIVE**
4. [PC] Entra > PIM > My roles > Groups > `PIM-Helpdesk-Recovery` > Activate, 1 hour, ticket = the incident number. → Active. **LIVE**
5. [PC] PowerShell 7: `Invoke-RecoveryTap.ps1 -IncidentNumber <INC> -TargetUserPrincipalName adm-ava.lin@<domain> ...` (an admin). → `REFUSED ... V3, transfer to IAM L2`. **LIVE**
6. [PC] The same tool for `nora.diaz`. → One-time TAP, 60 minutes, shown once; the incident shows "tap_issued" and no TAP value. **LIVE (hide the TAP)**
7. [Phone or private window] `nora.diaz` signs in with the TAP at https://mysignins.microsoft.com/security-info and adds a passkey within 10 minutes. → The passkey is listed; the TAP is used. **LIVE**
8. [PC] Deactivate the role. As `admin@` (Global Administrator, no recovery activation), issue a TAP to a test user in the portal. → Two hours later: Sentinel incident "Sign-in method reset outside the help-desk procedure", High. **LIVE**
9. [PC] VS Code: the WRONG CASES in `lab/servicenow/helpdesk-recovery/tests/recovery.test.mjs` and `lab/scripts/powershell/tests/Invoke-RecoveryTap.Tests.ps1`. → All pass. **LIVE (offline)**

## Say this (in your own words)

- Help-desk social engineering is how attackers got in at large companies; the CISA advisory on Scattered Spider describes calls that get MFA reset. (CISA AA23-320A; ADR 0042)
- Nothing the caller says decides the outcome: ServiceNow will not mark a recovery verified until the callback used the HR number and a second person confirmed; the TAP is one-time, 60 minutes, and goes to the manager, never to the caller. (ADR 0042, runbook help-desk-identity-verification.md)
- Verified ID with Face Check would add a selfie match, but Face Check is pay-per-use or needs the Entra Suite licence, so the lab uses callbacks and an alarm instead. (Learn "Face Check with Microsoft Entra Verified ID pricing", read 2026-12-05)

## If it goes wrong

- Step 2 saves: the business rule is not active, or its condition is not on `u_recovery_state`.
- Step 5 or 6 "no ACTIVE activation": PIM activation takes a minute to show; retry once.
- Step 6 ServiceNow 401: REST basic auth failed on this instance before (ADR 0042). Use an OAuth profile, or record the step and update the incident by hand.
- No alert after 2 hours: run the rule in Log Analytics; check which field holds the PIM justification (the open `verify:`).

## Undo

PR: `enable_helpdesk_recovery = false`. Delete nora's test passkey if she is a demo user. Close the incidents.
