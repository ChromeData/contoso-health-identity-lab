# 20. Checks on the code

Day 15 · 1 h · cost: $0 (GitHub Actions on a public repo; kind in WSL)

## Ticket (open it first)

- **Summary:** Ch20: prove each scanner fails on a bad file, on every pull request
- **Priority:** Medium
- **Request:** Show that Checkov and TruffleHog catch a known-bad fixture and pass its clean twin on every PR, run the Kubernetes permission check, and run the nightly drift check once on the new tenant.
- **Done when:** A PR shows the self-test green, and `config-drift` runs green against a fresh baseline.

## Must already exist

Chapter 21. Task B6 reversed for `config-drift` only: enable it again (Actions > config-drift > Enable workflow) after the baseline PR below. `pam harness` stays disabled for the whole run: it tests the earlier Vault and Guacamole build (ADR 0036), not this rebuild.

## Steps

1. [PC] VS Code: [`lab/pipelines/scanner-selftest/selftest.sh`](../../lab/pipelines/scanner-selftest/selftest.sh) and the two fixtures `fixtures/bad/main.tf`, `fixtures/good/main.tf`. **LIVE**
2. [PC] Any open PR > Checks > `lab-tests`. → The self-test: bad fixture caught, clean twin passed. **LIVE**
3. [PC] WSL: the Kubernetes role check, [`lab/k8s/rbac-lint/README.md`](../../lab/k8s/rbac-lint/README.md): `python3 rbac_lint.py fixtures/risky-rbac.yaml`. → It names the risky rules. **LIVE (offline)**. The cluster run is a **RECORD:** [`lab/evidence/k8s-rbac-lint/20261106T071006Z/`](../../lab/evidence/k8s-rbac-lint/20261106T071006Z/).
4. [PC] Fresh baseline for the new tenant: `lab/scripts/powershell/Export-IdentityConfig.ps1 -Public`, then put the result in `lab/config-baseline/identity-config.json` (the old file is the old tenant). PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-20-baseline`. **LIVE**
5. [PC] Enable `config-drift`, then Run workflow. → Green, no findings. **LIVE**

**PR flow for a check change, step by step:** P1 branch, P2 edit, P3 commit, P4 `bot-gh push`, P5 `bot-gh gh pr create`, P6 wait for the 5 checks, P7 read the plan, P8 Approve, P9 `bot-gh gh pr merge --squash`. A change that touches none of the paths in the `on: push: paths:` list of [`terraform-apply.yml`](../../.github/workflows/terraform-apply.yml) starts no apply: P10 and P11 do not happen. That list is `lab/terraform/` (less `aws/`, `k8s/` and `envs/operator/`), the two `lab/iga` rule files, `Set-AutoAssignmentPolicies.ps1`, the workflow itself and `pipeline-config.sh`.

## Say this (in your own words)

- A check counts only after it has been seen to fail: the scanners run on every PR against a fixture they must catch and a clean twin they must pass. (ADR 0026)
- The self-test is not one of the five required checks of the merge rule (`lab/pipelines/ruleset/main-protection.json`). So a red self-test shows on the PR, but it does not block the merge: a person must see it. Checkov and TruffleHog themselves are required checks. (ruleset, 2026-12-05)
- For TruffleHog, the self-test proves the detector, not the gate. The gate fails only on a secret that TruffleHog verifies as live, so a secret it cannot verify merges. No test file can hold a live secret. (ADR 0026, `selftest.sh`)
- A Checkov update once broke the nightly Kubernetes pipeline with no change on my side: a pod had no NetworkPolicy. I added a deny-all-inbound policy. (field note 6)
- The drift check reads the tenant every night and opens an issue; it never reverts anything by itself: the way back is always a PR. (ADR 0021, field note 5)

## If it goes wrong

- `config-drift` red at sign-in: bootstrap missing the `main` federated credential. `after-signup.sh --yes --only=B`. (field note 5)
- Drift shows a field nobody changed: Microsoft may have added a property. Check the audit log before you accept it. (field note 5)

## Undo

Disable `config-drift` again after the tear-down.
