# lab/pipelines/ports: the plan-and-apply flow on GitLab CI and Azure DevOps

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

The same Terraform, the same rules, the same no-secret sign-in to Azure as the GitHub workflows. Decision: [ADR 0084](../../docs/adr/0084-pipeline-ports-gitlab-and-azure-devops.md). Runbook: [C05](../../../demo/walkdown/backlog/C05-the-pipeline-on-gitlab-and-azure-devops.md). Trust: `modules/pipeline-ports-identity` (arrives with the Terraform pull request on Day 0).

| File | What |
|---|---|
| `gitlab/.gitlab-ci.yml` | checks, plan (id_token, read-only app), apply (main, protected environment, off by default) |
| `azure-devops/azure-pipelines.yml` | when it runs; `extends` the template |
| `azure-devops/templates/iac.yml` | checks, plan, apply (behind `applyEnabled`) |
| `azure-devops/templates/steps/tools.yml` | Terraform and conftest, SHA-256 checked |
| `findings/` | the GitLab `checks:rules` job run in its pinned image (2026-12-05) |

Origin: the layout and the three-system comparison come from the archived pipeline-ports lab (PAM-Cloud-Labs, `archive/lab-15-pipeline-ports`).

Tests: `python3 -I -m unittest discover -s lab/pipelines/tests -v` (needs PyYAML).
