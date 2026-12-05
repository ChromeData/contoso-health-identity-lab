# 28. Guest and partner access

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Day 19 (and 5 minutes on Day 20 for the review) · 2 h · cost: $0 (cross-tenant settings and CA080: Entra ID P1; access package and basic review: Entra ID P2; both in the E5 trial. Guests: External ID, first 50,000 monthly active users free. The guest governance add-on is NOT linked.)

Status: built and tested with mocks, not run in a tenant ([ADR 0043](../../lab/docs/adr/0043-guest-and-partner-access.md)).

## Ticket (open it first)

- **Summary:** Ch28: one partner tenant, one allowed group, an approved 90-day package, a review that removes the unconfirmed
- **Priority:** Medium
- **Request:** Let "Northwind Imaging" (your first lab tenant) request access through the package, block every other organisation, require MFA for its guests, and show a guest losing access when nobody confirms them.
- **Done when:** An allowed partner user gets the package; a partner user outside the group is refused; the unreviewed guest is removed; a hand-made invite raises the alarm.

## Must already exist

Chapters 4 and 13 (packages and reviews), 25 (`enable_identity_additions_detections = true`: the alarm of step 8 deploys with this chapter's PR). The FIRST lab tenant still signs in (RUN-PLAN B5 removed only its domain). In it, as its admin: security defaults on, two users (`li.chen`, `sam.ortiz`), a group `Contoso-Partner-Physicians` with `li.chen` only. Write down its tenant id and the group's object id.

## Steps

1. [PC] Entra > External Identities > Overview > Linked subscriptions: link the pay-as-you-go subscription (MAU billing, free tier). Entra > ID Governance > Dashboard: the guest governance panel says "Get started" (NOT linked). → Leave it unlinked. **LIVE**
2. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-28-partner`: `enable_b2b_governance = true`, `enable_guest_partner_controls = true`, `guest_partner` = Northwind Imaging, its tenant id, its domain, the group id, `b2b_review_duration_days = 1`, `b2b_review_starts_on` = today at 20:00 UTC (after step 5; the first review instance must find `li.chen`). → The plan adds the catalog, package, policy (review starts at the given time, 1 day), CA080 (report-only), and the Sentinel rule "Guest invited outside the partner access package". **LIVE**
3. [PC] Graph Explorer: send `terraform output -json guest_cross_tenant_requests`: first `partner` (POST), then `default` (PATCH). → Entra > External Identities > Cross-tenant access settings: Default inbound "Blocked"; Northwind Imaging inbound "1 group", trust MFA "Yes". **LIVE**
4. [PC] `post-apply/New-B2BConnectedOrganization.ps1` (from `b2b.tf`). → Connected organisation Northwind Imaging, state Configured; external user lifecycle: block, then delete. **LIVE**
5. [Private window] As `li.chen` of the partner tenant: the My Access link of "Affiliated Physicians", answer the credentialing question, submit. [PC] As the Medical Staff Office approver: approve. → `li.chen` gets the package, end date in 90 days; a guest account appears. **LIVE**
6. [Private window] As `sam.ortiz` (not in the group): the same link. → Refused: his organisation does not allow him in. **LIVE**
7. [PC] Sign-in logs > `li.chen` > Conditional Access: CA080 "Report-only: Success" with MFA from the home tenant. **LIVE**
8. [PC] Entra > Users > New user > Invite external user: a personal email address. → One hour later: Sentinel "Guest invited outside the partner access package", High. Delete that guest. **LIVE**
9. [PC] After 20:00 UTC: ID Governance > Access reviews > the "Affiliated Physicians" review. → One instance, reviewer the sponsors group, `li.chen` in scope. Do not answer. Day 20, after the instance ends: → the decision "Not reviewed", access removed, the guest blocked. **LIVE**

## Say this (in your own words)

- Partners come in only through a package with an approval, a 90-day end date and a monthly review where no answer removes access; nobody invites them by hand. (ADR 0043, ADR 0012, `b2b.tf`)
- Cross-tenant settings block every other organisation and let in one group of the partner's tenant, and I trust the partner's MFA so the guest does it once, at home. (ADR 0043; Learn "Cross-tenant access overview", read 2026-12-05)
- It costs nothing: guests count against 50,000 free monthly active users, and I use none of the governance features that bill per guest, such as inactive-guest reviews. (ADR 0043; Learn "ID Governance licensing for guest users", read 2026-12-05)

## If it goes wrong

- Step 2 apply refused with a guest governance message: the `b2b.tf` sponsor approval is counted as a billed feature (ADR 0043 `verify:`). Do not link the add-on. Switch to the Medical Staff Office group as approver by PR.
- Step 3 "conflicting settings": users and applications must both be blocked in the default (Learn). Send the body as rendered.
- Step 5 "you can't access this": `li.chen` is not in the partner group, or the partner entry was not saved.
- Step 9 shows no instance, or no one in it: the policy starts the review at `b2b_review_starts_on`, nobody starts it by hand. If step 5 ran after that time, the instance is empty: PR a later `b2b_review_starts_on` only if the series does not exist yet (the start cannot change after); else wait for the next monthly instance and record the gap in the ticket. Never edit the review in the portal: Terraform owns it.
- Step 9 not finished on Day 20: the instance stays open for `b2b_review_duration_days`. `verify:` that Entra accepts 1 day for an access-package assignment review (Learn), before Day 19.

## Undo

PR: both flags `false`. Graph Explorer: DELETE the partner entry; PATCH the default back to allowed. Delete the guest accounts. Unlink the External ID subscription if nothing else needs it.
