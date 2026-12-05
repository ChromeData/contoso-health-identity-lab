# C04. Rules on the plan, before it runs (and the supply-chain basics)

Backlog · 1 h 30 min · $0 · no licence

## Ticket (open it first)

- **Summary:** C04: refuse a Terraform plan that drops a break-glass exclusion, adds standing privilege or makes storage public
- **Priority:** High
- **Request:** Add the conftest rules to the pipeline, prove each rule refuses a bad plan, and add an SBOM and signed build provenance for the HR connector.
- **Done when:** A pull request that removes the break-glass exclusion fails with rule BG2; the normal plan passes; `gh attestation verify` succeeds on the connector package.

## Must already exist

Chapter 19 (the pull-request flow) and 20 (checks on the code). In WSL: `bash lab/policy/install-tools.sh ~/.local/bin`.

## Steps

1. [PC, WSL] `bash lab/policy/run.sh` → "PASS: 27/27", the good plan passes, the bad plan "refused as expected: BG1 BG2 PS1 PS2 PS3 SP1 SP2 SP3". **LIVE**
2. [PC] Open `lab/policy/terraform/break_glass.rego` and `lab/policy/data/standing-access.json` in VS Code. Explain BG2, the standing-access allowlist and the one public-storage exception (D02's certificate revocation list, with its RFC 5280 reason). **LIVE**
3. [PC, WSL] Branch `kan-c04-policy`. `cp lab/pipelines/supply-chain/policy-gate.yml .github/workflows/` and `git apply lab/pipelines/supply-chain/c04-plan-rules.patch`. The patch adds one step, "Rules on the plan (conftest)", to `.github/workflows/terraform-plan.yml` after "Change set fingerprint". It has no `continue-on-error`, so a refused plan fails the plan job. Nothing is typed live. `git diff` → the new step only. PR. **LIVE**
4. [PC] The PR's checks. → `policy-gate` green (rules + positive control), the plan job green with "N tests, N passed". **LIVE**
5. [PC] On a second branch, in `lab/terraform/modules/conditional-access/main.tf` CA001, change `excluded_groups = [var.break_glass_group_object_id]` to `excluded_groups = []`. PR. → The plan job fails: `BG2 ...require_mfa_all_users: the change removes 1 exclusion(s)`. Close the PR without merging. **LIVE**
6. [PC] After the C04 PR merges: Actions > policy-gate > Run workflow on `main`. Download nothing; in WSL `gh attestation verify hr-connector.tgz -R ChromeData/contoso-health-identity-lab` on the package built the same way (`tar` line in the workflow). → "Verification succeeded". (check on the day: a byte-identical package needs the same tar flags) **LIVE**

## Say this (in your own words)

- The rules read the plan, not the code, so a value hidden in a variable is still judged. (ADR 0083)
- A new standing admin needs a pull request to one reviewed file; the rule names it. (ADR 0083, `standing-access.json`)
- Every action is pinned to a commit SHA, the tools to a SHA-256, and the HR connector ships with an SBOM and signed provenance. (ADR 0083)

## How long, what it costs

1 h 30 min. GitHub Actions minutes on a public repository: $0. Attestations on a public repository go to the public Sigstore log: $0.

## If it goes wrong

- The real plan fails SP1 on an address that is legitimate: the module address changed. Add it to `standing-access.json` in its own PR with a reason.
- `git apply` refuses the patch: `terraform-plan.yml` changed since the patch was made. `git apply --3way lab/pipelines/supply-chain/c04-plan-rules.patch`, or add the step by hand from the patch text after "Change set fingerprint".
- `conftest` says "no policies found": the `--policy` path is relative to the wrong folder. The patch uses `${GITHUB_WORKSPACE}` paths; keep them.
- D02's plan fails PS1 or PS2: its addresses are not the ones in `public_storage_allowlist` (`module.cba_trust*.azurerm_storage_account.crl` and `...container.crl`). Fix the module address or the list, in its own PR with a reason.
- `gh attestation verify` finds nothing: the package bytes differ from the attested one. Use the workflow's own artifact or rebuild with the same tar flags.

## Undo

Revert the C04 PR (the workflow file and the patched step). Nothing to stop billing.
