# 7. Conditional Access and MFA

Day 1 (part 1: all report-only) and Day 9 (part 2: graduate) · 1 h each day · cost: $0

## Ticket (open it first)

- **Summary:** Ch07: Conditional Access as code, report-only first, then graduate one policy per PR
- **Priority:** Highest
- **Request:** Apply the sign-in policies in report-only mode, read the report-only results, then enforce them one pull request at a time.
- **Done when:** Each policy whose flag is on shows in Entra in the state that `ca_policy_states` in `lab.tfvars` gives it, and each graduation has its own merged PR.

## Must already exist

Chapter 21. E5 licences assigned to `admin@` and the test users (Day 0). Break-glass accounts (chapter 8) exist in the same apply.

## Steps

1. [PC, WSL] Second bootstrap pass for the Entra log export: `lab/setup/after-signup.sh --yes --only=B` once `loga-idlab` exists. → The diagnostic setting `entra-to-loga-idlab`. **LIVE (no camera)**
2. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-07-premium`: `enable_premium`, `enable_identity_protection_ca`, `enable_registration_ca`, `enable_device_code_block`, `enable_admin_session_controls` = `true`; every state `enabledForReportingButNotEnforced`. → The plan comment lists each policy as report-only, break-glass excluded. **LIVE**
3. [PC] Entra > Protection > Conditional Access > Policies. → Every policy "Report-only". **LIVE**
4. Day 9 [PC] Entra > Identity > Overview > Properties > Manage security defaults > Disabled. → Do this first: Entra refuses to enable a policy while they are on. **LIVE**
5. [PC] One PR per policy, CA001 first: change one `state` line to `"enabled"`. Paste the report-only counts in the PR body. → The plan diff is one line. **LIVE**
6. [PC] Entra > Monitoring & health > Sign-in logs > one sign-in > Conditional Access tab. → CA001 "Success" and enforced. **LIVE**

## Say this (in your own words)

- The first policy I tried to enforce failed with "400 BadRequest: Security defaults". A new tenant ships with security defaults on. I turned them off at 22:12 UTC; three other policies went on first, and CA001 (MFA for all users) went on 66 minutes later. The run sheet now says: graduate CA001 early. This time CA001 goes first. (field note 2, E30a, #79, #55)
- I graduated the policies one PR at a time, with the report-only counts in each PR body: 0 would-be blocks; CA010's 60 failures were my own device-code sign-ins. (E30)
- Risk-based policies act at High risk only; Medium goes to the SOC. (ADR 0015)
- CA006 asks a high-risk user for a secure password change. Every HR worker is synced from AD, and password writeback is not set up or tested in this lab, so for them CA006 acts as a block until writeback works. (ADR 0015)
- CA002 is report-only to gather data. CA021 is different: it is written but dormant. PIM asks for its authentication context only after CA021 is enforced, so in report-only it logs nothing, and PIM's own MFA check guards Tier-0 activation today. (`modules/conditional-access/admins.tf`)

## If it goes wrong

- `400 BadRequest: Security defaults`: step 4. (field note 2)
- You enforce CA010 and `az login --use-device-code` stops working: that is CA010 working. Sign in to `az` in WSL with `az login` (it prints a URL; open it in your browser), or use the CA010 exception group through the exception process.
- Sign-in logs empty: step 1 was skipped. (field note 1)

## Undo

A PR that sets the state back to report-only. Never edit a policy in the portal: the drift check reports it.
