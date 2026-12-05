# ADR 0042: Safe account recovery at the help desk

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** Accepted (lab). BUILT: `modules/helpdesk-recovery` (behind `enable_helpdesk_recovery`, off; `terraform test` 5 of 5), the ServiceNow check `lab/servicenow/helpdesk-recovery/` (`node --test` 17 of 17), the TAP tool `lab/scripts/powershell/helpdesk/Invoke-RecoveryTap.ps1` (Pester 16 of 16), the alarm `lab/kql/helpdesk-method-reset-outside-procedure.kql` (KqlLite 6 of 6; emulator cases written, not run). All with mocks. Not run in a tenant or on the ServiceNow instance. DESIGNED, not built: the incident fields are created by hand on the instance (`fields.json`).
- **Date:** 2026-12-05
- **Builds on:** `lab/docs/runbooks/help-desk-identity-verification.md` (the verification ladder V1 to V3), ADR 0016 (TAP), ADR 0020 (PIM), ADR 0011 (Verified ID out of scope)
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.

## Context

Attackers call help desks, pretend to be an employee, and ask for an MFA reset; then they sign in as the victim (CISA advisory AA23-320A, Scattered Spider). The lab has a written verification ladder, but nothing makes an analyst follow it: the help-desk role (PIM-Tier1-Helpdesk) can reset any workforce user's methods for 8 hours after one activation, and the alarm `auth-method-changed-by-admin.kql` rates the target, not the process.

Facts (Microsoft Learn and pricing pages, read 2026-12-05):

- A TAP: lifetime 10 to 43,200 minutes, one-time or multi-use; Authentication Administrators create TAPs for members (not admins); a TAP cannot be given to an external guest. No licence is named on the page.
- Microsoft Entra Verified ID: "Pay-as-you-go, Azure subscription required", free up to 50,000 transactions a month (pricing page). Face Check is billed per verification, or included in Microsoft Entra Suite, which has a free trial. Microsoft's identity-verified recovery journey (preview) builds on these.

## Options considered

1. **Keep the written procedure and trust the analyst.** Rejected: that is the control the attack defeats.
2. **Verified ID with Face Check for every recovery.** The strongest remote check (a selfie matched to a verified photo). Rejected for this lab: Face Check is pay-per-use, or needs a third trial (Entra Suite) plus a Verified ID authority with a `did:web` domain file; and the basic Verified ID service is a metered pay-as-you-go service. Not run: needs Microsoft Entra Suite or pay-per-use Face Check.
3. **The procedure as code at three points (chosen):** ServiceNow refuses to mark a recovery "verified" until the ladder's checks pass; the TAP can be issued only by a narrow PIM role activated with the incident number, through a tool that re-checks everything; an alarm fires on any method change without that activation.

## Decision

| Step | Control | Where |
|---|---|---|
| Ticket | Every recovery is a ServiceNow incident with recovery fields | `lab/servicenow/helpdesk-recovery/fields.json` |
| Verify | "Verified" is refused unless: callback on the HR-record number (never a number the caller gives, caller ID or an Entra phone method), the callback reached the person, V2 = manager confirms on the manager's HR number plus video or in person, V2-C = the charge nurse in person, urgency raises the check to in person, the verifier is recorded and is not the caller, the TAP goes to the manager, the charge nurse or the person in person. Privileged targets and break-glass are refused (V3: IAM L2) | `ContosoRecoveryVerification.js`, `br_recovery_verified.js` |
| Who may issue | `PIM-Helpdesk-Recovery`: role-assignable, eligible-only, Authentication Administrator ONLY, scoped to AU-Workforce-Standard; activation at most 1 hour, MFA, justification and ticket number | `modules/helpdesk-recovery` |
| Issue | `Invoke-RecoveryTap.ps1`: needs an ACTIVE activation, a verified V2 or V2-C incident for the same account assigned to the analyst; refuses admins, role-assignable group members, guests, disabled accounts, break-glass; one-time TAP of at most 60 minutes; work note without the TAP value | `lab/scripts/powershell/helpdesk/` |
| What is refused | A multi-use TAP; a TAP over 60 minutes; a TAP read to the caller; a phone method added on the caller's word; any admin target; break-glass | the tool, the check, the runbook |
| Alarm | A method change by a person with no recovery activation carrying an incident number in the 8 hours before: High for a TAP or no activation, Medium otherwise | `helpdesk-method-reset-outside-procedure.kql` |

## Consequences

- **The tenant TAP policy still allows 480 minutes**, because the joiner workflow needs it (ADR 0016). The 60-minute limit is the tool's; the alarm and the work note are the check on someone who issues a TAP in the portal instead.
- **The verification still rests on people** (the callback, the video call). The code makes skipping a step visible and blocks the state change; it cannot see a convincing deepfake on a video call. Face Check is the answer to that, and it is not run here.
- **ServiceNow is a stand-in for the hospital's real phone system:** the callback is recorded by the analyst, not placed by ServiceNow.
- **The ServiceNow REST call** from the tool uses the analyst's credential. On `dev467702` basic REST auth returned 401 on 2026-12-03 (cause not found): the first live run may need an OAuth profile instead.
- **verify (first run):** the PIM justification field in AuditLogs (`ResultReason` or `AdditionalDetails`); the PIM `assignmentScheduleInstances` filter on a group.

## How it is measured

Fill after running.

| Measure | Source | Target |
|---|---|---|
| TAPs issued with a verified incident and an activation | Alarm results vs. ServiceNow | 100 % |
| Refusals shown live | Runbook 27 steps 2 and 5 | caller-supplied number refused; admin target refused |
| Alarm on a portal TAP without activation | Sentinel incident | 1 High |

## Amendment (2026-12-05, second review)

Two residual risks, stated plainly:

- **The old road is still open.** `PIM-Tier1-Helpdesk` keeps Authentication Administrator at the workforce AU (chapter 9). An analyst who activates it can issue a TAP in the portal for up to 8 hours with no ServiceNow check. Only the alarm and the work note catch it. Closing it means removing that role from the Tier-1 group (a PR on `modules/pim`); not done in this run.
- **The alarm is wide.** `helpdesk-method-reset-outside-procedure.kql` accepts any recovery activation with any incident number in the 8 hours before a reset (`ActivationWindow = 8h`, the Tier-1 cap), although the recovery role lasts 1 hour, and it matches on the actor only, not on the target. One ticketed activation covers resets of any user for 8 hours. A 1-hour window and a target match are the next change; the harness cases and the rule period change with them.

## Revisit trigger

- The lab gets Microsoft Entra Suite, or the owner accepts a third trial: add Face Check to V2 and V3.
- Microsoft's identity-verified recovery leaves preview with no extra licence.
- The joiner workflow gets a delivery channel other than email: lower the tenant TAP maximum to 60.

## Evidence

- `lab/terraform/modules/helpdesk-recovery/`, `tests/recovery.tftest.hcl`
- `lab/servicenow/helpdesk-recovery/` and `tests/recovery.test.mjs`
- `lab/scripts/powershell/helpdesk/Invoke-RecoveryTap.ps1`, `lab/scripts/powershell/tests/Invoke-RecoveryTap.Tests.ps1`
- `lab/kql/helpdesk-method-reset-outside-procedure.kql`, `lab/scripts/monitoring/tests/IdentityAdditions.Tests.ps1`
- `demo/walkdown/27-safe-account-recovery.md`

## Sources (read 2026-12-05)

- Learn, "Configure a Temporary Access Pass" (updated 2026-12-02): https://learn.microsoft.com/en-us/entra/identity/authentication/howto-authentication-temporary-access-pass
- Learn, "Face Check with Microsoft Entra Verified ID pricing" (updated 2026-03-27): https://learn.microsoft.com/en-us/entra/verified-id/verified-id-pricing (Entra Suite trial or paid, or pay-as-you-go per verification)
- Microsoft Entra pricing: https://www.microsoft.com/en-us/security/business/microsoft-entra-pricing (Verified ID pay-as-you-go, first 50,000 transactions a month free, Azure subscription required; Entra Suite $12 a user a month with a free trial)
- CISA advisory AA23-320A (Scattered Spider): https://www.cisa.gov/news-events/cybersecurity-advisories/aa23-320a
