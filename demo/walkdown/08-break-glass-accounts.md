# 8. Break-glass accounts

Day 1 · 1 h · cost: $0 (two FIDO2 keys you already own, or passkeys)

## Ticket (open it first)

- **Summary:** Ch08: two break-glass accounts, out of every policy, with a drill and an alarm
- **Priority:** Highest
- **Request:** Make the two emergency admin accounts, register a key on each, prove they are excluded from every Conditional Access policy, and run the drill.
- **Done when:** `01-Verify-Baseline.ps1` passes every check, and the drill record shows a sign-in with each key.

## Must already exist

Chapter 7 step 2 (the premium apply makes the accounts and `Break-Glass-Admins`). Never sign in as a break-glass account from the hidden recorder: the tool refuses it.

## Steps

1. [PC] Entra > Identity > Users > search "break". → Two accounts, members of `Break-Glass-Admins`. **LIVE**
2. [PC] Register one passkey per account: [`lab/terraform/docs/human-steps.md`](../../lab/terraform/docs/human-steps.md), step 6. The first run used software passkeys (drill runbook, "Lab deviation"); a hardware key is better. Show no serial on camera. **LIVE**
3. [Mac or PC] `lab/scripts/powershell/01-Verify-Baseline.ps1`. → Every check PASS, including "break-glass excluded from every CA policy". **LIVE**
4. [PC] Show the exclusion in code: `lab/terraform/modules/conditional-access/` and its tests. **LIVE**
5. [PC] Drill: [`lab/docs/runbooks/break-glass-drill.md`](../../lab/docs/runbooks/break-glass-drill.md); `Invoke-BreakGlassDrill.ps1` for the pre-checks. Then each account signs in with its key. **LIVE**
6. [PC] Day 8, after Sentinel: Sentinel > Incidents. → The `break-glass-signin.kql` incident for each sign-in. **LIVE**

## Say this (in your own words)

- Break-glass accounts are excluded from every policy, and that is checked in code and in the tenant, not by memory. (ADR 0003)
- The first drill: 2 accounts enabled, 11 of 11 policies excluded the group, one usable passkey each, the Sentinel rule on, sign-in logs flowing. (E49)
- A sign-in by either account raises an alarm in Sentinel. (E49)

## If it goes wrong

- A policy does not exclude the group: the plan check fails first; fix the code, not the portal.
- The key will not register: Authentication methods policy > FIDO2 not enabled yet. Run `post-apply/Set-AuthenticationMethodsPolicy.ps1` (dry run first).

## Undo

Do not delete them during the run. After the tear-down they stay in the tenant, which costs nothing. Keep the keys.
