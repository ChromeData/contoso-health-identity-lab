# ADR 0003: Conditional Access exclusions and break-glass strategy

- **Status:** Accepted (lab). RAN · tenant: the 10 CA policies of E12 exclude `Break-Glass-Admins` (E12, E13); the first lab drill ran on 2026-11-05 and checked the 11 policies that existed then (E49); CA061 came on 2026-11-08, so the lab tenant had 12, each excluding the group in code. Lab deviations, recorded: one software passkey per account, kept on the operator Mac (Windows Credential Manager on the PC since 2026-11-15), not two hardware keys in separate safes (E11d); the seeded passwords were not rotated (E11f, PR #226), and the walk-down rotates them on Day 1 (chapter 8). Not run: `Convert-BuildAccountToEligible.ps1`. Amended 2026-12-05: the "only exclusion" rule below is read as "only standing exclusion" (see Exclusions).
- **Date:** 2026-10-20
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.

## Context

Conditional Access (CA) is the most effective control in the tenant, and the
easiest way to lock everyone out of it. One wrong policy can do it: MFA
required for all users before admins have registered methods, or a location
block that catches the on-call admin. In a hospital, losing admin access
during an incident affects patient care. The design needs:

- a way back in that doesn't depend on CA
- that way back in being visible every time anyone uses it
- policy changes that can be observed before they're enforced

## Options considered

1. **No exclusions.** Rely on admins' own MFA. Rejected: a policy mistake or
   an MFA-provider outage leaves no recovery path.
2. **Exclude named break-glass users on each policy.** It works, but every
   policy carries its own list, and a new policy that forgets one breaks the
   invariant without anyone noticing.
3. **One break-glass group, excluded from every policy, with two cloud-only
   accounts (chosen).** A single invariant that can be checked.
4. **Keep break-glass in scope through a dedicated policy that requires a
   phishing-resistant authentication strength,** instead of excluding it.
   It's stronger if FIDO2 always works, and it fails closed if the policy
   engine or the method itself is the problem (verify: current Microsoft
   emergency-access guidance on exclusion vs. dedicated policy).

## Decision

**Break-glass accounts:**

- Two accounts, `bg-admin-01` and `bg-admin-02`, cloud-only on the
  `*.onmicrosoft.com` domain, so they don't depend on AD, sync or a custom
  domain.
- Both are members of the role-assignable `Break-Glass-Admins` group, which
  holds **standing Global Administrator**. This is the only standing
  privileged assignment for people in the design. Two workload
  identities also hold standing Tier-0 rights: APPLY (ADR 0005) and the
  lab operator (ADR 0024).
- Their credential is **FIDO2 security keys**: two per account, kept in
  separate safes. The seeded password is rotated after apply and kept only
  as sealed backup material. Microsoft's mandatory MFA for admin portals
  still applies to them.

**Exclusions:**

- `Break-Glass-Admins` is excluded from **every** CA policy, by object ID.
- That is the **only** exclusion the standard allows. Any other carve-out is
  done by **scoping inclusion** instead. For example, CA005 targets a pilot
  group rather than excluding everyone who isn't in it.
- *Amendment 2026-12-05.* The code allows one more kind: a time-boxed
  exception group `CA0NN-Exclusion-<reason>`, through the exception process
  (`conditional-access-design-principles.md` §3, `exception-process.md`).
  CA010 has the input for it (`ca010_exception_group_object_ids`, and
  `ca010_excluded_applications`). So break-glass is the only **standing**
  exclusion. Exception groups are tenant ids, so they are set in
  `terraform.tfvars`, never in `lab.tfvars`; no capture-log row records one.

**Rollout:** every policy starts **report-only**. Promotion to enforced is
one policy per PR, through `lab.tfvars`. CA002 (phishing-resistant MFA for
admins) is enforced only after every in-scope admin has a phishing-resistant
method registered.

**Alerting:** any break-glass sign-in, successful or failed, interactive or
non-interactive, triggers an alert. The threshold is 1.

## Consequences

- **A checkable invariant.** `01-Verify-Baseline.ps1` check 4 FAILs and
  exits 1 if any policy doesn't exclude the group. The script says not to
  enforce CA until it passes.
- **The excluded accounts rely on their credential, not on CA.** The
  compensating controls are FIDO2 keys, mandatory admin-portal MFA, and the
  threshold-1 alert across `SigninLogs` and `AADNonInteractiveUserSignInLogs`.
- **Risk: group membership grants GA plus a CA bypass.** Adding anyone to
  `Break-Glass-Admins` gives them both. Three things limit this:
  - Role-assignable groups restrict who can change membership (verify).
  - Terraform declares the members, so an out-of-band addition shows up as
    drift on the next plan.
  - `pim-group-member-added-outside-pim.kql` alerts High on any addition to
    the group, matched by its object ID. `ca-policy-changed.kql` alerts when
    a policy's exclusions change outside the CI apply identity. Both are
    deployed by `modules/monitoring` (`itdr.tf`) and have not fired in a
    tenant.

  The APPLY pipeline identity can change this group (ADR 0005).
- **Risk: the seeded password is in Terraform state,** which the PLAN
  identity and any same-repo PR can read. It stays exposed until the
  post-apply rotation in human step 6 is done. **Open on 2026-11-07:** a
  read showed both accounts' password was last set at creation (capture
  log E11f), so the seeded value still works. The owner rotates it with
  `lab/scripts/break-glass/rotate-password.sh` (runbook
  [break-glass-password-rotation](../runbooks/break-glass-password-rotation.md)).
  After that the value in state is stale (`ignore_changes = [password]`
  keeps a plan from setting it back). Removing the password method
  entirely is not possible for a cloud user, so the rotated password is
  the backup, and the passkey is the sign-in.
- **Risk: the tenant-creation account is also a standing Global
  Administrator** until it is converted. `Convert-BuildAccountToEligible.ps1`
  turns it into a 180-day eligible assignment, and refuses unless
  break-glass, the CA exclusion, alerting and the Global Administrator
  activation policy all check out first. It has never run; until it does,
  `01-Verify-Baseline.ps1` flags the account.
- **The detection matches the accounts' object IDs** (since 2026-11-07,
  BUILT; live after the merge's apply). `break-glass-signin.kql` matches
  `UserId` against the break-glass users' immutable object IDs, which
  Terraform renders from `modules/groups`. Renaming an account no longer
  blinds it (harness case `renamed-account-by-object-id`). The `bg-admin-NN@`
  name pattern stays as a second match, for a new account before its ID is
  applied. One sign-in now gives one incident, one Teams card and one
  ServiceNow ticket per account per day: later alerts become work notes on
  that ticket.
- **Drills.** The design calls for one sign-in drill per key every 90
  days (`lab/docs/runbooks/break-glass-drill.md`). `Invoke-BreakGlassDrill.ps1`
  automates the checks around it: a read-only preflight, then reading the
  sign-ins and alerts back from Log Analytics and writing the record. The
  first drill ran in the lab on 2026-11-05 with one software passkey per
  account (the runbook's lab deviation): Pass, Sentinel incident #42 for
  both sign-ins, no changes made (`lab/evidence/drills/README.md`, E49). In
  production the sign-ins stay manual, with hardware keys.
- **Workload identities are out of scope.** User-scoped CA doesn't apply to
  service principals, including the pipeline identities. CA for workload
  identities is a separate licence (verify: Workload ID Premium). Pipeline
  identities are covered in ADR 0004 and ADR 0005.

## Revisit trigger

- Microsoft changes its emergency-access guidance or the mandatory-MFA
  scope.
- A break-glass alert fires outside a logged drill, which means an incident
  review.
- Anyone asks for a second CA exclusion. The answer is scoping, or a new ADR.
- Passwordless for all users (risk-based CA) is added. Re-check that
  break-glass is still excluded from the new policies.

## Evidence

- `lab/terraform/modules/groups/main.tf` (`bg-admin-01`/`02`,
  `Break-Glass-Admins`, standing GA)
- `lab/terraform/modules/groups/variables.tf` (onmicrosoft.com domain; at
  least two accounts)
- `lab/terraform/modules/conditional-access/` (header in `main.tf`, and
  `excluded_groups` on every policy)
- `lab/terraform/modules/conditional-access/variables.tf` (`policy_states`
  validation)
- `lab/terraform/envs/dev/lab.tfvars` (every policy in `ca_policy_states`
  report-only)
- `lab/kql/break-glass-signin.kql`, `lab/kql/pim-group-member-added-outside-pim.kql`,
  `lab/kql/ca-policy-changed.kql`
- `lab/scripts/powershell/01-Verify-Baseline.ps1` (checks 2–5)
- `lab/terraform/README.md` (human step 6)
- `lab/docs/runbooks/break-glass-drill.md` (drill procedure; first lab drill 2026-11-05, E49)
- `lab/scripts/powershell/Invoke-BreakGlassDrill.ps1` (drill checks; ran
  2026-11-05, E49)
- `lab/scripts/powershell/post-apply/Convert-BuildAccountToEligible.ps1`
  (never run)
- `lab/evidence/drills/README.md` (drill log; first entry 2026-11-05, E49)
