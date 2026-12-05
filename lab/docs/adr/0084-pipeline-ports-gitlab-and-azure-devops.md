# ADR 0084: The plan-and-apply flow on GitLab CI and Azure DevOps, with the same no-secret sign-in

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** RAN · harness, partly (2026-12-05): the GitLab job `checks:rules` ran in its pinned image on this PC ([record](../../pipelines/ports/findings/2026-12-05-gitlab-checks-rules-in-pinned-image.txt)). BUILT: both pipeline files pass 11 structure tests, each checker also catching a broken copy; `modules/pipeline-ports-identity` passes 7 mocked runs and the `envs/bootstrap` wiring 2 more. Not run on GitLab.com or Azure DevOps; no federated credential exists.
- **Date:** 2026-12-05 (amended 2026-12-05 after review 2: see the amendment below)
- **Scope:** Contoso Health lab scenario. Backlog chapter C05.
- **Reuses:** the archived pipeline-ports lab (PAM-Cloud-Labs, `archive/lab-15-pipeline-ports`, 2026-12-02): its `extends`-template layout for Azure Pipelines, its image pinning, and its comparison of the three systems' token scopes.

## Context

Many hospital IT teams and their vendors run GitLab or Azure DevOps, not GitHub. The lab's pipeline signs in to Azure with GitHub's OIDC token (ADR 0004): no stored secret. The skill to show is that the same trust works on the other two systems, and where each one puts the boundary.

## Options considered

1. **Add federated credentials to the EXISTING plan and apply apps** (`modules/pipeline-identity`). Same permissions, more trusted subjects.
2. **New app registrations per CI system.** Clean separation, but two more identities with Graph write roles to govern.
3. **Client secrets in CI variables.** The thing the lab removed.

## Decision

Option 1, with apply behind a second key:

| | GitLab CI | Azure DevOps |
|---|---|---|
| Token | `id_tokens:` on the plan and apply jobs only, `aud: api://AzureADTokenExchange` | Azure Resource Manager service connection, "Workload identity federation (manual)", `AzureCLI@2` with `addSpnToEnvironment` |
| Plan trust (read-only app) | Flexible credential: `sub` matches `project_path:<group>/<project>:ref_type:branch:ref:*` **and** `project_id` equals the numeric id | The plan service connection's issuer and subject, copied from its page |
| Apply trust (write app) | `ref:main` only, protected environment `prod`, manual start | Apply connection, `prod` environment with an Approvals check, `main` only |
| Rules on the plan | conftest in the plan and apply jobs (C04) | the same |
| Off by default | `enable_gitlab_apply` + `allow_second_apply_path` | `enable_ado_apply` + `allow_second_apply_path` |

- **ADR 0024 keeps one path that can write to the tenant.** A second apply path doubles the Tier-0 paths, so it needs two flags in one reviewed change. The chapter shows plan on both systems; apply on them is optional.
- Images are pinned by digest (GitLab), tools by SHA-256 (both). No checkout keeps a Git credential.
- Azure DevOps runs from `templates/iac.yml` through `extends`, so the service connections can require that template.

## Consequences

**Positive**
- One set of permissions; three CI systems; no secret on any of them.

**Negative, said plainly**
- **GitLab:** the flexible credential is a Microsoft preview, and Learn says the Terraform providers do not support it yet, while azuread 3.10.0 has the resource. The runbook has the `az rest` fallback. Without a flexible credential, each branch needs its own subject (20 credentials per app at most).
- **Azure DevOps:** the trust is "this service connection", not a branch. Branch control is a check a project admin sets on the connection; a reviewer must look at both (archived lab 15 COMPARISON.md).
- **Azure DevOps idToken lifetime:** a long plan can outlive it (verify on the day; the providers' service-connection mode refreshes it).
- Only GitHub lets the YAML file narrow the built-in token; GitLab and Azure DevOps scope it in project settings, which need their own review.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| Structure tests (pins, token audience, apply on main only, no secret-like variable) | `lab/pipelines/tests/` | 11/11. Harness: 11/11 (2026-12-05) |
| GitLab merge request: plan job signs in and posts a plan; rules pass | C05 steps 3-5 | fill after running |
| GitLab job from a fork or another project is refused by Entra (AADSTS700213 or similar) | C05 step 6 | fill after running |
| Azure DevOps PR: plan stage signs in through the service connection | C05 steps 8-10 | fill after running |

## Amendment 2026-12-05: the free self-hosted job is the default, and the value is said plainly (review 2)

- Azure DevOps' free Microsoft-hosted job has, for new organizations,
  needed a request form and a wait of several business days. The Learn
  page read on 2026-12-03 says it is granted once billing is linked, but
  that could not be checked from here. The template now takes a
  `selfHostedPool` parameter, and `azure-pipelines.yml` sets it to
  `Default`: the free self-hosted job (granted automatically), an agent in
  WSL that the runbook registers with a one-day token. `""` switches back
  to Microsoft-hosted agents once the hosted job is granted. A test checks
  all three stages. Check the grant on the day.
- C05 needs two sign-ups for a plan-only port. The backlog README lists it
  under "do last".

## Revisit trigger

- The lab adopts GitLab or Azure DevOps as the main CI: move the apply path there and retire GitHub's (one path only).
- Flexible federated credentials reach general availability.

## Evidence

- `lab/pipelines/ports/gitlab/.gitlab-ci.yml`, `lab/pipelines/ports/azure-devops/` (main file and templates), `lab/pipelines/ports/findings/`
- `lab/terraform/modules/pipeline-ports-identity/`, `lab/terraform/envs/bootstrap/additions-cloud*.tf`
- Runbook `demo/walkdown/backlog/C05-the-pipeline-on-gitlab-and-azure-devops.md`

## Sources (read 2026-12-05)

- GitLab Docs, "Configure OpenID Connect in Azure to retrieve temporary credentials": `id_tokens`, subject `project_path:<group>/<project>:ref_type:branch:ref:<branch>`, `az login --federated-token`.
- GitLab Docs, "Compute minutes": "Free tier namespaces receive 400 compute minutes per month". GitLab Docs, "Identity verification": phone or card verification for medium- or high-risk sign-ups (no charge).
- Microsoft Learn, "Use an Azure Resource Manager service connection" (updated 2026-12-03): workload identity federation recommended; new connections use the Entra issuer; the Azure DevOps issuer retires 2027-07-01.
- Microsoft Learn, "Configure and pay for parallel jobs" (updated 2026-12-03): one free Microsoft-hosted job, 60 minutes a run, 1,800 minutes a month, granted after the organization is linked to an Azure subscription for billing; one free self-hosted job, granted automatically.
- Microsoft Learn, "Flexible federated identity credentials (preview)" (ms.date 2026-09-18): GitLab issuers supported; mutable subjects must also match `project_id`; Terraform providers not yet supported (as written on that page).
