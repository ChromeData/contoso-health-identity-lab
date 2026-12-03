# 13. Access governance

Day 5 · 1 h · cost: $0

## Ticket (open it first)

- **Summary:** Ch13: access reviews by risk tier, expiry, and a blocked combination
- **Priority:** High
- **Request:** Turn on the access reviews for each risk tier, show a package that expires, and prove that a nurse cannot get the controlled-substance package next to her nurse package.
- **Done when:** The review series exist in Entra, and My Access refuses the conflicting request with the incompatibility message.

## Must already exist

Chapters 3 and 4. A fallback reviewer group: repo Variable `TF_ACCESS_REVIEW_FALLBACK_GROUP_OBJECT_ID`, or the plan fails.

## Steps

1. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-13-reviews`: `enable_access_reviews_privileged`, `_requestable`, `_inactive` = `true`. → Output-only for two of them; read why in `lab.tfvars`. **LIVE**
2. [Mac or PC] `terraform output -json access_review_definitions > reviews.json`, then `post-apply/New-AccessReviewDefinitions.ps1 -DefinitionsPath reviews.json` (`-WhatIf` first). **LIVE**
3. [PC] Entra > Identity Governance > Access reviews. → Tier-0 and Tier-1 privileged group reviews, quarterly. **LIVE**
4. [PC] As a nurse test user: My Access > Pharmacy - Controlled Substances Apps > Request. → "You cannot request access as you currently have incompatible group membership(s)…". **LIVE**
5. [Mac or PC] `lab/scripts/powershell/09-SoD-Report.ps1`. → Per rule: people holding both sides. **LIVE**

## Say this (in your own words)

- Reviews follow risk: unanswered privileged and requestable access is removed; birthright clinical access is never removed because a reviewer did not answer. (ADR 0012)
- A nurse holding the nurse package was refused the controlled-substance package by the incompatibility link. (E39c)
- The first SoD report ran 9 rules; for the nurse versus dispensing rule, 0 people held both sides. (E71)

## If it goes wrong

- Plan fails "fallback group": set the repo Variable, then re-run the plan.
- `New-AccessReviewDefinitions.ps1` gets 403: the Graph session needs `AccessReview.ReadWrite.All`. (E53)
- Turning a review flag off does not remove a policy review: switch it off in the portal (human step 12).

## Undo

Entra > Access reviews > the series > Delete. Flags back to `false` by PR.
