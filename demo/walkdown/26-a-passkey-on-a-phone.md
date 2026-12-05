# 26. A passkey on a phone finishes the phishing-resistant sign-in

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Day 17 · 1 h 30 min · cost: $0 (passkeys and Microsoft Authenticator are in every Entra plan; Conditional Access and authentication strengths need Entra ID P1, in the E5 trial)

Status: built and tested with mocks, not run in a tenant ([ADR 0041](../../lab/docs/adr/0041-authenticator-passkey-finishes-phishing-resistant-admin-sign-in.md)).

## Ticket (open it first)

- **Summary:** Ch26: admins sign in with a passkey in Authenticator; CA002 goes from report-only to enforced
- **Priority:** Highest
- **Request:** Register a device-bound Authenticator passkey for each lab admin, check break-glass, then enforce CA002 with a one-line PR.
- **Done when:** CA002 is enforced, an admin sign-in with a passkey succeeds and one with password and push is refused, and the break-glass check passed in the same week.

## Must already exist

Chapters 7 and 8 (CA009 enforced, break-glass accounts with their keys). A phone with Android 14+ or iOS 17+ and Microsoft Authenticator. Bluetooth on the PC and the phone.

## Steps

1. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-26-authenticator-aaguids`: `enable_authenticator_admin_passkeys = true`, `admin_fido2_allowed_aaguids` = the two values from `terraform output` of the gate (`authenticator_aaguids`). → The plan changes only the admin strength's FIDO2 combination. **LIVE**
2. [PC] Entra > Users > `adm-raj.patel` > Authentication methods > Add > Temporary Access Pass, one-time, 60 minutes. → The pass shows once. **LIVE (hide the pass)**
3. [Phone] Authenticator > Add account > Work or school > sign in with the TAP > Create passkey. → "Passkey created". **LIVE**
4. Repeat steps 2 and 3 for `adm-ava.lin` and `adm-mei.tanaka`. → Each user's Authentication methods page shows "Passkey (Microsoft Authenticator)". **LIVE**
5. [PC, WSL] `08-Measure-KPIs.ps1`. → `admin_phishing_resistant_device_bound_pct` = 100 (standing and eligible admins; break-glass is counted apart). Keep the output line. **LIVE**
6. [PC] `Invoke-BreakGlassDrill.ps1` ([08](08-break-glass-accounts.md)). → PASS. PR `kan-26-bg-check`: `break_glass_check_passed_on` = today, `admins_with_passkey_pct` = the step 5 value. Paste the step 5 output line and the drill result into the PR description: the reviewer checks both numbers against them. **LIVE**
7. [PC] PR `kan-26-enforce-ca002`: one line, `CA002 = "enabled"`. → The plan diff is one line; the gate output `ready_for_ca002 = true`. The gate stores this change: later plans (re-takes, the nightly drift plan, the Day 27 tear-down) do not check the date again. CA021 stays report-only in this run (ADR 0020 gives its own three changes). **LIVE**
8. [PC] Private window: sign in to the Entra admin center as `adm-raj.patel`, choose "Face, fingerprint, PIN or security key", scan the QR code with the phone. → Signed in. Sign-in log > Conditional Access: CA002 Success. **LIVE**
9. [PC] Private window: the same account, "Other ways to sign in" > password, then any second method offered. → Refused: a stronger method is required. Sign-in log: CA002 Failure. **LIVE**
10. [PC] VS Code: `lab/terraform/modules/admin-passkey-gate/tests/gate.tftest.hcl`, `wrong_enforce_with_no_break_glass_check`. → The plan refuses CA002 without the check. **LIVE (offline)**

## Say this (in your own words)

- The admins' only accepted key is a device-bound passkey in Authenticator: the admin strength allows just the two Authenticator models, so a software key or a synced passkey is refused. (ADR 0041; Learn "Enable and support passkeys in Authenticator", read 2026-12-05)
- CA002 went to enforced with a one-line change. The PR carries the measured 100 % and the drill date; the plan refuses the line without them, and the reviewer checks both against the KPI output and the drill log. The plan cannot measure the admins itself. This closes half of the first run's gap: CA021 stays report-only. (ADR 0041, ADR 0020, `modules/admin-passkey-gate`)
- A hardware key would add a separate device, spares, and no dependence on the phone, Bluetooth or Apple and Google services; in production each admin carries two. (ADR 0041)

## If it goes wrong

- Step 3 "can't register": attestation is enforced, so register in the app, not by scanning a QR code from the PC (Learn). Check the phone's OS version.
- Step 7 plan refused: read the gate's message; it names the missing check.
- Step 8 no QR prompt: Bluetooth is off on one device, or the PC blocks it.
- A re-take after chapter 27 (Day 18 or later): each TAP of steps 2 to 4 is a method reset in the portal with no recovery activation, so chapter 27's alarm raises a High incident for it. Close each incident with KAN-26.
- Someone is locked out after step 7: sign in with break-glass, PR `CA002 = "enabledForReportingButNotEnforced"`. Never edit the policy in the portal.

## Undo

PR: `CA002 = "enabledForReportingButNotEnforced"`, then `enable_authenticator_admin_passkeys = false` and `admin_fido2_allowed_aaguids = []`. Delete the Authenticator passkeys from each admin's Authentication methods page.
