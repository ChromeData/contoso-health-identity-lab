# ADR 0083: Rules on the Terraform plan before it runs, and the supply-chain basics

- **Status:** RAN · harness (2026-12-05): 24 of 24 OPA unit tests pass, and 27 of 27 after the amendment below ([record](../../policy/findings/2026-12-05-run-2.txt)); the positive control passes the good fixture and refuses the bad one with all 8 rule ids ([record](../../policy/findings/2026-12-05-run.txt)); the GitLab job `checks:rules` ran in its pinned conftest image ([record](../../pipelines/ports/findings/2026-12-05-gitlab-checks-rules-in-pinned-image.txt)). A mutation run (two rules weakened) failed 2 tests, as it must. Not yet in the repository's pipeline: no real plan was judged. BUILT: the `policy-gate.yml` template (SBOM and attestations).
- **Date:** 2026-12-05 (amended 2026-12-05 after review 2: see the amendment below)
- **Scope:** Contoso Health lab scenario. Backlog chapter C04.

## Context

The pipeline already scans the code (Checkov, TruffleHog; ADR 0026) and a human approves every apply (ADR 0005). Neither looks at what the plan **does to identity**. Three changes would pass today's checks and hurt the tenant: a Conditional Access policy that loses its break-glass exclusion (ADR 0003), a standing privileged role (ADRs 0002, 0020), and storage the internet can read. A reviewer can miss them in a long plan; a rule cannot.

## Options considered

1. **Open Policy Agent with conftest on `terraform show -json`.** Judges the plan, not the code, so values from variables and modules are resolved. Rules in Rego, unit-tested with `opa test`. Runs the same on GitHub, GitLab and Azure DevOps (C05).
2. **Checkov custom policies.** Already in the pipeline, but they read the code: a break-glass exclusion that a variable empties is invisible.
3. **HashiCorp Sentinel.** Needs HCP Terraform (paid tiers). The lab runs plain Terraform in GitHub Actions.
4. **Azure Policy.** Judges Azure resources after the fact; Entra objects (Conditional Access, directory roles) are outside it (ADR on Azure Policy guardrails, another backlog).

## Decision

Option 1, in `lab/policy/`:

| Rule | Refuses |
|---|---|
| BG1 | A Conditional Access policy (create or update) that excludes no user and no group |
| BG2 | An update that removes an exclusion the policy had before |
| SP1 | A new Entra directory role assignment whose address is not in the reviewed allowlist (`lab/policy/data/standing-access.json`: break-glass, the PIM groups, Connect Health) |
| SP2 | An active PIM-for-Groups assignment that is permanent or has no end |
| SP3 | Owner, User Access Administrator, RBAC Administrator or Contributor at subscription or management-group scope, unless allowlisted |
| PS1-PS3 | Anonymous blob access, a public container, a Google bucket or dataset grant to `allUsers`/`allAuthenticatedUsers` |

- A value Terraform will only know at apply (a group the same plan creates) is not judged as empty (`after_unknown`).
- **The allowlist is a reviewed file.** A new standing privilege needs its own pull request to that file; the code owner sees it. (The same file holds the one public-storage exception: see the amendment.)
- **Supply chain.** The lab already pins every GitHub Action to a full commit SHA (a test now keeps it true). Added: OPA and conftest pinned by version **and** SHA-256; a CycloneDX SBOM of the HR connector (the code that writes to Entra) made by `anchore/sbom-action`; build provenance and the SBOM attested with `actions/attest` (Sigstore, public log for a public repository). Verify with `gh attestation verify hr-connector.tgz -R ChromeData/contoso-health-identity-lab`.

## Consequences

**Positive**
- The plan is refused before a person reviews it, with the rule id and the reason.
- The same rules run on three CI systems (C05).

**Negative, said plainly**
- Rules see only what Terraform plans. A change made in the portal is the drift check's job (ADR 0021).
- SP1 works on addresses. Renaming a module address in a refactor fails SP1 until the allowlist follows: noisy on purpose.
- An attestation proves where and how a package was built, not that it is safe (GitHub says the same).

## How it is measured

| Measure | Source | Target |
|---|---|---|
| Unit tests | `opa test lab/policy/terraform lab/policy/data` | all pass. Harness: 24/24, then 27/27 after the amendment (2026-12-05) |
| Positive control | `lab/policy/run.sh` | good passes, bad refused with 8 ids. Harness: as expected (2026-12-05) |
| A real lab plan passes | `run.sh plan.json` in `terraform-plan.yml` | 0 failures. fill after running |
| A PR that removes the break-glass exclusion is refused | C04 step 5 | BG2 on the PR. fill after running |
| SBOM and provenance verify | `gh attestation verify` | "Verification succeeded". fill after running |

## Amendment 2026-12-05: one public-storage exception, and the pipeline step as a patch (review 2)

- **The CRL of backlog D02 is a reviewed exception to PS1 and PS2.** D02
  publishes the lab CA's certificate revocation list in a public container,
  because RFC 5280 needs a CRL to be readable without a sign-in, and Entra
  ID fetches it from the internet (ADR 0071). Without an exception, the
  gate would refuse D02's plan, and the two chapters could not both run.
  The exception is a `public_storage_allowlist` in `standing-access.json`
  with a reason per address, read by PS1 and PS2 the same way SP1 and SP3
  read their lists. PS3 (Google) has no exception. Three new tests: the
  real `module.cba_trust` addresses pass, and another public account is
  still refused with the same list.
- **The pipeline step ships ready.** C04 used to tell the owner to type a
  line into a workflow step by a name that did not exist ("What this plan
  will change"; the real step is "Plain-English summary", which has
  `continue-on-error: true` and deletes its plan JSON). The step is now a
  patch, `lab/pipelines/supply-chain/c04-plan-rules.patch`: a new step
  "Rules on the plan (conftest)" after "Change set fingerprint", with no
  `continue-on-error`, so a refused plan fails the plan job. `git apply
  --check` passes on the branch it was made from.

## Revisit trigger

- The lab moves to HCP Terraform: compare with Sentinel policies.
- A rule refuses a legitimate change twice in a month: change the rule, not the allowlist.

## Evidence

- `lab/policy/` (rules, tests, data, fixtures, `run.sh`, `install-tools.sh`, findings)
- `lab/pipelines/supply-chain/policy-gate.yml`, `lab/pipelines/tests/test_ports_and_supply_chain.py`
- Runbook `demo/walkdown/backlog/C04-rules-on-the-plan.md`

## Sources (read 2026-12-05)

- GitHub releases (API): OPA v1.23.0 (2026-11-26), conftest v0.71.1 (2026-10-06); SHA-256 values from each release's checksum file, written in `install-tools.sh`.
- GitHub Docs, "Using artifact attestations" and "Artifact attestations" concepts: `id-token: write` + `attestations: write`; public repositories use the Sigstore public-good instance and transparency log; verify with `gh attestation verify -R`.
- `actions/attest` v4.2.2 and `anchore/sbom-action` v0.24.4 inputs read from their `action.yml` at the pinned commits.
