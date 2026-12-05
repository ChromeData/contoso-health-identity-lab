# ADR 0078: Reviewing the attack paths in Active Directory, as a defender (BloodHound CE)

- **Status:** BUILT. `lab/bloodhound/up.sh` (offline compose check passed 2026-12-05: pinned 9.10.1, 127.0.0.1 only, .env mode 600), `lab/bloodhound/transfer.sh` (stub test passed 2026-12-05), `lab/scripts/dc/hardening/Invoke-SharpHound.ps1` and `Remove-StaleAttackPaths.ps1` (ASCII and dry-run checks). Never run against DC01. Backlog chapter D09.
- **Date:** 2026-12-05 (amended 2026-12-05 after review 2: see the amendment below)
- **Scope:** Contoso Health lab scenario, the owner's own lab domain only. Not a real employer.

## Context

PingCastle (chapter 11) scores AD hygiene. It does not show PATHS: chains
of group memberships and ACL rights that let a low-tier account reach Tier
0. BloodHound shows those chains; defenders use it to find and cut them
before an attacker does.

An attack-path check was planned before, as a before-and-after count next
to the PingCastle score, but its setup was never committed and no run is
recorded in the capture log. `Find-ShadowAdmins.ps1` calls on-premises AD
paths "BloodHound territory" and leaves them out.

## Options considered

1. **BloodHound Community Edition with SharpHound, DCOnly collection
   (chosen).** SpecterOps' own free products (BloodHound CE Apache-2.0,
   SharpHound GPL-3.0); the tool AD defenders and auditors expect.
2. **PingCastle only.** Already in the lab; no path view.
3. **Microsoft Defender for Identity lateral movement paths.** Needs the
   MDI sensor and licence (ADR 0023 keeps it staged).

## Decision

1. BloodHound CE runs on the owner's PC in WSL Docker (`lab/bloodhound/up.sh`):
   SpecterOps' compose file pinned to 9.10.1 by SHA-256, every port on
   127.0.0.1, database passwords from the lab's secret store.
2. Collection on DC01 through Run Command (`Invoke-SharpHound.ps1`):
   SharpHound v2.18.0 pinned by SHA-256, collection method DCOnly (LDAP to
   the DC only; no sessions, no connections to other hosts), a temporary
   Defender exclusion for its own folder removed in a `finally` block, the
   zip sent to a one-hour write-only blob URL, nothing left on DC01.
3. Review in the UI: the pre-built searches for the shortest paths to
   Domain Admins and to Tier Zero objects, and AD CS paths.
4. Fix two findings through the lab's hardening scripts
   (`Remove-StaleAttackPaths.ps1`). Both are predicted from the build code,
   not yet seen:
   - **A** `svc-vault-rotator` holds Reset Password on AdminSDHolder, so it
     can reset every Domain Admin. Its only user (the Vault stand-in) is
     retired (ADR 0036). Fix: remove the ACEs, disable the account.
   - **B** `tier0-admin-01/02` are standing Domain Admins for a check-out
     set that no longer exists. Fix: out of Domain Admins, disabled.
   If the review shows a different top path, fix that one and record why.
5. Collect again, upload again, and show the paths are gone.

## Consequences

- **Defensive use only.** The chapter collects from the owner's own domain,
  reads paths, fixes them and re-scans. It contains no exploitation steps.
- **Defender may still block SharpHound** with the path exclusion. If so,
  the chapter records that as a finding (the control works) and stops; it
  does not turn Defender off.
- **Cost:** BloodHound CE $0. DC01 must run (RUN-PLAN DC days); the blob is
  KB-sized and lives for the session only (amendment: not in the evidence
  store).
- **adminCount stays 1** on the B accounts after they leave Domain Admins.
  They keep the AdminSDHolder ACL; harmless while disabled. verify: clean
  it if BloodHound still lists them as Tier Zero.
- **PC resources:** BloodHound CE's minimum is 8 GB RAM, 4 cores, 10 GB disk.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| Paths to Domain Admins before | BloodHound CE pre-built search, screenshot | fill after running |
| Paths to Domain Admins after the review's fixes | same | every path classified (vaulted by design, fixed, or accepted with a reason); none through A (amendment 2026-12-05) |
| Defender exclusion removed | script output | "removed: yes" |

## Amendment 2026-12-05: written against the lab as it is now (review 2)

The decision above was written before core chapters 25 to 35 existed.
Review 2 found that three parts of it no longer fit the lab. This amendment
replaces decisions 2, 4 and 5 where they disagree; the rest stands.

- **Finding A is not present in the current build.** Chapter 2 runs
  `02-Configure-Domain.ps1` with `VaultAccounts=tier0-only`, which does not
  make `svc-vault-rotator` or its AdminSDHolder rights. `Remove-StaleAttackPaths.ps1`
  keeps fix A only for a domain built the old way; today it reports "does
  not exist". The Key Vault secret step of the old runbook is removed: no
  such secret exists.
- **Finding B is not a fix any more.** `tier0-admin-01` and `-02` are Domain
  Admins on purpose: the Delinea vault of chapter 31 holds and rotates their
  passwords, and a person gets one only through an approved, recorded
  check-out (ADR 0050). Removing them from Domain Admins and disabling them
  would break chapter 31. The script now only reports them (enabled,
  member, not delegable, days since the last password change) and refuses
  `Fix=B`. The review confirms that the path ends at a vaulted account.
- **Other paths.** Any other path that the review shows is recorded in the
  chapter's findings table and fixed in its own pull request to the
  hardening scripts, never typed live. A review with no unintended path is
  a valid result.
- **Where the zip goes.** Not the evidence store. Its account-level
  immutability keeps every new blob for 6 years, it has no `bloodhound`
  container, and its firewall does not admit DC01's NAT address. A
  SharpHound zip is a map of every user, group and right in the domain: the
  hospital keeps it for the review only. `lab/bloodhound/transfer.sh` makes
  a throwaway account in its own resource group (shared key off, no
  anonymous access, firewall Deny with DC01's NAT address and the
  operator's PC only), signs a one-hour, create-and-write user delegation
  SAS for one blob, and deletes the group after the review. The local
  copies are deleted too (runbook Undo).
- **Order.** D09 runs after chapter 31 (the vaulted accounts exist and are
  rotated) and not on the N01 hub day (the firewall does not allow the
  upload).
- **Wording.** The context paragraph named private working files and
  secret-store entry names of an earlier setup; it now says only that a
  check was planned and never recorded.
- **Measure B changes:** "Paths through B" is replaced by "every path to
  Domain Admins classified: vaulted by design, fixed, or accepted with a
  reason".

## Revisit trigger

- MDI is deployed (ADR 0023): compare its lateral movement paths with
  BloodHound's.

## Evidence

- `lab/bloodhound/up.sh`, `lab/bloodhound/README.md`
- `lab/bloodhound/transfer.sh`, `lab/bloodhound/tests/transfer.test.sh`
- `lab/scripts/dc/hardening/Invoke-SharpHound.ps1`, `lab/scripts/dc/hardening/Remove-StaleAttackPaths.ps1`
- `lab/scripts/dc/02-Configure-Domain.ps1` (where both predicted paths are made)
- Runbook: `demo/walkdown/backlog/D09-reviewing-attack-paths-in-active-directory.md`

## Sources (read 2026-12-05)

- https://github.com/SpecterOps/BloodHound (Apache-2.0); release v9.10.1, 2026-11-19 (GitHub API)
- https://github.com/SpecterOps/SharpHound (GPL-3.0); release v2.18.0, 2026-11-12, asset digest sha256:e2338709...c169
- https://bloodhound.specterops.io/get-started/quickstart/community-edition-quickstart (requirements, 127.0.0.1 binding, admin password)
