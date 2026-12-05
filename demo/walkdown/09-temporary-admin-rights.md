# 9. Temporary admin rights

Day 2 · 1 h 30 min · cost: $0

## Ticket (open it first)

- **Summary:** Ch09: PIM tiers; an admin activates the help-desk role for a limited time
- **Priority:** Highest
- **Request:** No admin keeps standing rights. Build the PIM tier groups as code, make the named admins eligible, and show one activation with a reason and an end time.
- **Done when:** PIM shows the admin eligible (with an end date), then active for at most 8 hours after the activation.

## Must already exist

Chapter 7 step 2. The `adm-` accounts: `post-apply/New-AdminAccounts.ps1` (dry run first). PIM eligibility needs HR people, so the approvers may wait for chapter 1; do the eligibility on Day 3 if needed.

## Steps

1. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-09-pim`: `enable_pim_tiers`, `enable_global_admin_pim_policy`, `enable_helpdesk_au_scoping`, `enable_pim_demo_readers` = `true`. → The plan adds the Tier 0 and Tier 1 groups and their policies. **LIVE**
2. [PC] `post-apply/Set-PimGroupEligibility.ps1` (dry run, then real). → Each member eligible, each with an end date. **LIVE**
3. [PC] As the help-desk admin: Entra > Identity Governance > Privileged Identity Management > My roles > Groups > PIM-Tier1-Helpdesk > Activate. Reason: the ticket number. Duration: 1 hour. **LIVE**
4. [PC] PIM > My roles > Active assignments. → Active, with the end time. **LIVE**
5. [PC] Show the policy in code: [`lab/terraform/modules/pim/README.md`](../../lab/terraform/modules/pim/README.md). **LIVE**

## Say this (in your own words)

- I used PIM for Groups: a person is eligible for a group, and the group holds the role. Activation caps: Tier 0 is 4 hours, Global Administrator and Privileged Authentication Administrator 2 hours, Tier 1 8 hours. (ADR 0002, ADR 0020)
- Admins with eligible-only access went from 0 to 2 against the first-day baseline. Still standing, and I say so: the build account's Global Administrator, the two break-glass accounts, the robot identities, and the Domain Admin accounts in Active Directory, which PIM cannot reach. (E72, ADR 0030)
- I play every admin and every approver in this lab. So an approval here shows the mechanics, not two independent people. No Tier-0 activation ran in the first build. (E188, ADR 0020)

## If it goes wrong

- Activation asks for approval you did not expect: Tier-1 approval is on only for Intune, User Administrator and the IGA group. (ADR 0020)
- "No eligible assignments": step 2 did not run, or the person is not in HR yet.
- Activation fails with an auth-context error: CA021 must be enforced before PIM requires `c1` (three separate changes, `lab/terraform/envs/dev/README.md`).

## Undo

PIM > the active assignment > Deactivate. Flags back to `false` by PR if you stop here.
