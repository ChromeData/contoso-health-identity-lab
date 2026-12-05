# 14. Service accounts and robots

Day 5 · 45 min · cost: $0

## Ticket (open it first)

- **Summary:** Ch14: inventory the apps and managed identities and give each app an owner
- **Priority:** Medium
- **Request:** List all app registrations, managed identities and third-party apps in the new tenant, with findings by severity. Record two named owners for each app in scope; the Tier-0 pipeline identities are owned by a role.
- **Done when:** The second inventory run shows 0 identities with no owner.

## Must already exist

Chapters 3 and 4 (the apps exist). `lab/iga/nhi-owners.json` updated with the new tenant's object ids (no secret).

## Steps

1. [PC] `lab/scripts/powershell/06-NHI-Inventory.ps1` (first run, no owner register). → Counts by type and findings by severity; some with no owner. **LIVE**
2. [PC] Open the CSV. Pick the ones with no owner. **LIVE**
3. [PC] Edit `lab/iga/nhi-owners.json`: two owners each. PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-14-nhi-owners`. → Docs-only plan: `terraform plan` shows Skipped. **LIVE**
4. [PC] Run it again with `-OwnersRegisterPath lab/iga/nhi-owners.json`. → 0 with no owner. **LIVE**
5. [PC] Entra > Enterprise applications > App management policies (or `post-apply/Set-AppGovernancePolicy.ps1` output). → No new secrets, 180-day certificates. **LIVE**

## Say this (in your own words)

- The first inventory found 19 non-human identities and 27 findings; 8 had no accountable person. (E70)
- After the owner work the re-run found 0 without an owner: 8 apps have two named owners, and the 5 Tier-0 pipeline identities have no Entra owner on purpose, a role owns them. Managed identities and vendor apps are out of scope. (E70a, ADR 0018)
- User-type service accounts are not in this inventory: `svc-soc-automation`, `adm-labops`, and the AD accounts `svc-backup` and `svc-vault-rotator`. Nothing rotates the AD two since Vault was retired. (E70, ADR 0036)

## If it goes wrong

- The script lists Microsoft's own apps: they are counted, not listed. That is by design. (E70)
- A docs-only PR is stuck on "Pending": it should not be; the plan job reports Skipped. Re-run the checks.

## Undo

Nothing to undo: the inventory only reads.
