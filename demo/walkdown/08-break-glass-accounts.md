# 8. Break-glass accounts

Day 1 · 1 h · cost: $0 (two FIDO2 keys you already own, or passkeys)

## Ticket (open it first)

- **Summary:** Ch08: two break-glass accounts, out of every policy, with a drill and an alarm
- **Priority:** Highest
- **Request:** Make the two emergency admin accounts, register a key on each, prove they are excluded from every Conditional Access policy, and run the drill.
- **Done when:** `01-Verify-Baseline.ps1` shows 0 FAIL (the build-account WARN is expected until `Convert-BuildAccountToEligible.ps1` runs), both passwords are rotated, the drill record shows a sign-in with each key, `BREAK_GLASS_GROUP_ID` is set, and the Day 8 drill sign-in raises the Sentinel incident.

## Must already exist

Chapter 7 step 2 (the premium apply makes the accounts and `Break-Glass-Admins`). Never sign in as a break-glass account from the hidden recorder: the tool refuses it.

## Steps

1. [PC] Entra > Identity > Users > search "break". → Two accounts, members of `Break-Glass-Admins`. **LIVE**
2. [PC] Register one passkey per account: [`lab/terraform/docs/human-steps.md`](../../lab/terraform/docs/human-steps.md), step 6. The first run used software passkeys (drill runbook, "Lab deviation"); a hardware key is better. Show no serial on camera. **LIVE**
3. [PC, WSL] Rotate the seeded password of each account. Terraform made it, so it is in Terraform state, which the PLAN identity can read (ADR 0003, E11f: never rotated in the first run). Signed in to `az` as `admin@` (a human Global Administrator, never the operator): `lab/scripts/break-glass/rotate-password.sh bg-admin-01` (dry run), then `--apply`; the same for `bg-admin-02`. Follow [`break-glass-password-rotation.md`](../../lab/docs/runbooks/break-glass-password-rotation.md); where it says the Mac and an old tenant id, use WSL and the new tenant id (the script reaches Credential Manager through the Keychain port, [BUILD-ON-THIS-PC](BUILD-ON-THIS-PC.md) section 2). → For each account, `lastPasswordChangeDateTime` is later than `createdDateTime`. The new value is only in Credential Manager. **LIVE (no camera)**
4. [PC] `lab/scripts/powershell/01-Verify-Baseline.ps1`. → 0 FAIL, including "break-glass excluded from every CA policy". One WARN is expected on Day 1: the build account is still a standing Global Administrator (E13 had the same). **LIVE**
5. [PC] Show the exclusion in code: `lab/terraform/modules/conditional-access/` and its tests. **LIVE**
6. [PC] Drill: [`lab/docs/runbooks/break-glass-drill.md`](../../lab/docs/runbooks/break-glass-drill.md); `Invoke-BreakGlassDrill.ps1 -Phase Preflight` for the pre-checks. Then each account signs in with its key. **LIVE**
7. [PC] GitHub > Settings > Secrets and variables > Actions > Variables > New repository variable: `BREAK_GLASS_GROUP_ID` = the object id of `Break-Glass-Admins` (Entra > Groups > the group > Overview). It is not a secret. The `tenant-tests` workflow of [35](35-the-tenants-settings-as-tests.md) stops without it. (RUN-PLAN Day 1, D1.) **LIVE (no camera)**
8. [PC] Day 8 (Sentinel is on from the evening of Day 2): do the drill sign-in again, one key for each account, with a change ticket. The Day 1 sign-ins raise nothing: the rule is near-real-time, it judges each row only when the row arrives, and on Day 1 there was no Sentinel. Then `Invoke-BreakGlassDrill.ps1 -Phase Verify -DrillStartUtc <time of the first sign-in>`. → Sentinel > Incidents: the High `break-glass-signin.kql` incident for each account, about 10 minutes after the sign-in reaches the workspace (E49). **LIVE**

## Say this (in your own words)

- Break-glass accounts are excluded from every policy, and that is checked in code and in the tenant, not by memory. (ADR 0003)
- The first drill, on 2026-11-05: 2 accounts enabled, 11 of 11 policies excluded the group (CA061, the twelfth, came three days later), one usable passkey each, the Sentinel rule on, sign-in logs flowing. (E49)
- In the first run I did not rotate the seeded passwords, so the value in Terraform state still worked (E11f). This time I rotate them on Day 1. (ADR 0003)
- A sign-in by either account raises an alarm in Sentinel. (E49) So the drill sign-in runs again on Day 8: the Day 1 sign-ins came before Sentinel.

## If it goes wrong

- A policy does not exclude the group: the plan check fails first; fix the code, not the portal.
- The key will not register: Authentication methods policy > FIDO2 not enabled yet. Run `post-apply/Set-AuthenticationMethodsPolicy.ps1` (dry run first).

## Undo

Do not delete them during the run. After the tear-down they stay in the tenant, which costs nothing. Keep the keys.
