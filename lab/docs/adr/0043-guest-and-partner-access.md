# ADR 0043: Guest and partner access

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** Accepted (lab). BUILT: `modules/guest-partner-access` (behind `enable_guest_partner_controls`, off; `terraform test` 5 of 5), the alarm `lab/kql/guest-invited-outside-access-package.kql` (KqlLite 4 of 4; emulator cases written, not run). The access package, approval, end date and review were already BUILT in `modules/entitlement` `b2b.tf` (ADR 0032; never applied). All with mocks. Not run in a tenant.
- **Date:** 2026-12-05
- **Builds on:** ADR 0032 (vendor access), ADR 0034 (contractors), ADR 0012 (no answer removes access), ADR 0003 (break-glass excluded)
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.

## Context

`b2b.tf` already gives an affiliated clinic's physicians an access package: they request it, an internal sponsor approves, it ends after 90 days, and a monthly review removes anyone not confirmed. Two controls were missing: who may be invited at all (any Entra organisation can be invited by default), and how a guest must sign in. The design principles also had no guest persona (CA080 to CA089 were reserved for guests and partners).

Licence facts (Microsoft Learn, read 2026-12-05):

- Cross-tenant access settings: setting trust (MFA from the home tenant) or targeting specific users, groups or applications needs Entra ID P1 on the tenant that configures it (E5 trial).
- Guests are billed by External ID monthly active users (MAU); the tenant must be linked to an Azure subscription; the first 50,000 MAU are free (pricing page).
- ID Governance for guests: features that were in Entra ID P2 (basic access packages, approvals, expiry, basic reviews, removing the guest when the last assignment ends) are not billed to the guest governance add-on. Governance-only features ARE billed per guest per month, with no free tier, once the add-on is linked: sponsors from the user profile as approvers, inactive-guest reviews, machine-learning review helpers, "mark guest as governed", Lifecycle Workflows for guests, direct assignment by email. Since January 2026 those cannot be created without the add-on.

## Options considered

**Who may come in:**

1. **Leave the default (any Entra organisation).** Rejected: any user of any tenant can be invited by anyone with an inviter role.
2. **An allow-list of domains in the external collaboration settings.** Useful for social and email guests; it cannot name a group inside a partner tenant.
3. **Cross-tenant access settings (chosen):** the default blocks inbound B2B collaboration from every Entra organisation; the one partner tenant is allowed for ONE group in that tenant, and its MFA is trusted.

**How the owner shows a partner with no second paid tenant:** the owner's FIRST lab tenant still exists after its trials ended (Entra ID Free; RUN-PLAN B5 removes only its domain). It plays "Northwind Imaging": a free tenant, a group of partner users, security defaults for MFA. A personal Microsoft account is the fallback for the invite-by-hand demo; it cannot be a connected organisation's member.

**How guests sign in:** CA080 "Require MFA for partner guests": the partner tenant's B2B guests, MFA (satisfied by the trusted home MFA), a new sign-in every 8 hours; report-only first, one PR to enforce.

## Decision

| Requirement | Control | Where |
|---|---|---|
| Access through a package, with approval | Connected organisation, catalog "Affiliated Partners", package "Affiliated Physicians", internal sponsor approval with the Medical Staff Office group as fallback | `modules/entitlement` `b2b.tf` |
| End date | 90 days; an extension is approved again | `b2b.tf` |
| Review; not reviewed = out | Monthly review, no answer removes access; the guest is blocked, then deleted, when the last assignment ends | `b2b.tf`, `New-B2BConnectedOrganization.ps1` |
| Who can be invited | Default inbound B2B blocked; the partner allowed for one group; partner MFA trusted | `modules/guest-partner-access` (`cross_tenant_requests`) |
| Sign-in rule | CA080, report-only first | `modules/guest-partner-access` |
| Alarm | A guest invited by a person, not by entitlement management: Medium; a non-partner address: High | `guest-invited-outside-access-package.kql` |
| $0 | Link External ID MAU billing (free tier). Do NOT link the guest governance add-on. Use none of its features | runbook 28 step 1 |

## Consequences

- **The default block stops every other Entra organisation**, including partners nobody listed. That is the point; a new partner is a PR that adds it.
- **The partner decides who is in its group.** Contoso decides that only that group gets in, and its sponsors approve each person.
- **verify (first run):** the billing table lists "Sponsor policy is applied to assignment" as billable; the licensing table lists "internal sponsors as approvers (from connected organisations)" as P2. If the portal refuses the `b2b.tf` policy without the add-on, switch the approver to the Medical Staff Office group as a specific approver (a PR on `modules/entitlement`, not built here). Also check that `access_recommendation_enabled` in the review is not the billed machine-learning helper.
- **Not run:** nothing here has reached a tenant.

## How it is measured

Fill after running.

| Measure | Source | Target |
|---|---|---|
| Partner user in the allowed group requests the package | My Access, approval | Delivered, 90-day end date |
| Partner user NOT in the group is invited | Invitation result | Refused by cross-tenant settings |
| Guest not reviewed | Review result, then the guest's account | Access removed, account blocked |
| Guest governance meter | Entra > ID Governance > Dashboard | Not linked; $0 |

## Revisit trigger

- A second partner: add it by PR, with its own group.
- The lab links the guest governance add-on: sponsors from the profile and inactive-guest reviews become possible, each billed.
- Microsoft changes what is billed for guests.

## Evidence

- `lab/terraform/modules/guest-partner-access/`, `tests/guest.tftest.hcl`
- `lab/terraform/modules/entitlement/b2b.tf`
- `lab/kql/guest-invited-outside-access-package.kql`
- `demo/walkdown/28-guest-and-partner-access.md`

## Sources (read 2026-12-05)

- Learn, "Cross-tenant access overview" (updated 2026-10-13): https://learn.microsoft.com/en-us/entra/external-id/cross-tenant-access-overview (P1 for trust and targeting; block all users means block all apps)
- Learn, "External ID Pricing" (updated 2026-06-19): https://learn.microsoft.com/en-us/entra/external-id/external-identities-pricing (MAU billing, link a subscription)
- Learn, "Microsoft Entra ID Governance licensing for guest users" (updated 2026-10-06): https://learn.microsoft.com/en-us/entra/id-governance/microsoft-entra-id-governance-licensing-for-guest-users (billable actions; P2 features not billed; no free tier)
- Learn, "Microsoft Entra ID Governance licensing fundamentals" (updated 2026-11-17): https://learn.microsoft.com/en-us/entra/id-governance/licensing-fundamentals
- Microsoft Entra pricing: https://www.microsoft.com/en-us/security/business/microsoft-entra-pricing (External ID: first 50,000 MAU free)
