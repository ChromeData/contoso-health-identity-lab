# 21. The lab in VS Code and GitHub

Day 0 (part 1: bootstrap and the first PR) and Day 15 (part 2: the overview) · 2 h on Day 0, 30 min on Day 15 · cost: cents (state storage, Key Vault)

## Ticket (open it first)

- **Summary:** Ch21: bootstrap the pipeline in the new tenant and apply the free tier
- **Priority:** Highest
- **Request:** Make the PLAN and APPLY identities in the new tenant, point GitHub at them, and apply the free tier (resource group, Log Analytics, Key Vault, evidence store) through one reviewed pull request.
- **Done when:** The PR shows a plan comment from the PLAN identity, you approved the `prod` deployment, the apply run is green, and `gh auth status` on this PC shows no `ChromeData` login.

## Must already exist

Day 0 lines 1 to 5 of [RUN-PLAN](RUN-PLAN.md). In the WSL clone: `lab/setup/handback.env` filled in; the tools from `lab/setup/install-wsl-tools.sh` (task B12). Branch `kan-d0-free-tier` (task B10). `gh auth status` in WSL shows **your** account, not the bot: step C makes that account the `prod` reviewer, and the bot cannot set repo variables.

## Steps

1. [PC, WSL] `lab/setup/after-signup.sh` (dry run). → You see steps A to F, each line marked `(dry)`. **LIVE**
2. [PC, WSL] `lab/setup/after-signup.sh --yes`. Approve the device-code sign-in as `admin@` in the browser. → Step A makes the state account; step B applies `envs/bootstrap` and prints the PLAN and APPLY client ids; step C sets the GitHub variables and the `prod` environment. **LIVE**
3. [PC] GitHub > Settings > Environments > `prod`. → Required reviewer is you, "Prevent self-review" is on, "Allow administrators to bypass" is off, deployment branch is `main` only. (Step C reads the first two back and stops if they are wrong.) **LIVE**
3a. [PC, WSL] `gh auth logout`, then `gh auth status`. → No `ChromeData` login. Do the same in Windows (PowerShell). From now on, approve only in the browser. Sign in to `gh` again only to run step C again, then sign out. Why: the bot key and the AI agents are on this PC ([the approval rule](../../lab/pipelines/docs/3-why-a-public-repo.md#the-approval-rule)). **LIVE (no camera)**
4. [PC, WSL] Push the prepared branch and open the PR as the bot, in the WSL clone:
   `bash lab/scripts/operator/github-bot/bot-gh push kan-d0-free-tier`, then `bash lab/scripts/operator/github-bot/bot-gh gh pr create --base main --head kan-d0-free-tier --fill`. → A PR by `contoso-health-lab-bot[bot]`. **LIVE**
5. [PC] The PR > Checks. → `terraform plan`, `checkov (IaC scan)`, `trufflehog (secret scan)`, `terraform validate + test (mocked)` and `Pester + PSScriptAnalyzer + shell tests` turn green. **LIVE**
6. [PC] Read the plan comment. → Plain words on top ("will create"), the raw plan under *Technical details*. **LIVE**
7. [PC] Files changed > Review changes > Approve > Submit review. **LIVE**
8. [PC, WSL] `bash lab/scripts/operator/github-bot/bot-gh gh pr merge <PR number> --squash`. → Actions shows a new `terraform-apply` run, waiting. **LIVE**
9. [PC] The run > Review deployments > tick `prod` > Approve and deploy. → The apply job runs; the summary lists the resources added. **LIVE**
10. Day 15 [PC]: the overview. VS Code: `lab/terraform/envs/dev/lab.tfvars`, then GitHub > Actions (all runs), Pull requests > Closed (one PR per change). **LIVE**

## Say this (in your own words)

- The pipeline signs in to Azure and Entra with no stored secret: GitHub's OIDC token is swapped for a short Entra token. A pull request gets the read-only PLAN identity; only an approved `prod` job gets APPLY. (ADR 0004)
- PLAN is read-only to the tenant, but it can read the Terraform state, and the state holds the break-glass passwords. (risk register R02)
- I am the only human. The bot opens and merges each pull request; I approve it and each apply. My own GitHub login is signed out of this PC; I approve in the browser. ([the approval rule](../../lab/pipelines/docs/3-why-a-public-repo.md#the-approval-rule))
- The AI review comment on each Terraform PR says "not set": Azure OpenAI is off in the rebuild, to save cost. The review is advisory, never a required check.
- The APPLY identity is Tier 0, because it can manage directory roles. The controls are the human gate and the separate, human-applied bootstrap, not a privilege boundary. (ADR 0005)
- In the first run, the nightly drift check could not sign in for six nights, because the bootstrap was not re-applied after a new federated credential was added. A broken check now opens an issue by itself. (field note 5)

## If it goes wrong

- `AADSTS700213 No matching federated identity record`: bootstrap is not applied, or the repo was renamed. Re-run step B (`--only=B`). (field note 5)
- First PR plan fails on the state blob: the envs/dev state was not seeded. Re-run `--only=B`.
- Apply refused by the gate: the PR author or merger was not the bot. Close it; open it again with `bot-gh`.

## Undo

Tear-down (RUN-PLAN). The bootstrap root is human-only: never in a PR.
