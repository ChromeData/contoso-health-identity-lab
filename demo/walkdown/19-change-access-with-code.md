# 19. Change access with code

Day 3 · 1 h · cost: $0 (one apply, no new Azure resource)

**Run this before Sam's hire in chapter 1.** His hire needs this package. Order on Day 3: the roster load (chapter 1, "Before the hire", H1 to H7), chapter 3 step 1 (the governance PR), then this chapter, then H8 and the hire.

Why after the roster load: after each apply with access packages on, `terraform-apply` writes the automatic access rules (`Set-AutoAssignmentPolicies.ps1`). That step refuses, and turns the run red, while no worker in a birthright department has a hire date. The Terraform part is then live, but the run is red. The governance PR has the same limit, so it also comes after the roster load.

## Ticket (open it first)

- **Summary:** Ch19: move AWS access from the nurse package to a cloud engineer package
- **Priority:** High
- **Request:** Nurses do not use AWS. Take AWS off the nurse access package, add a cloud engineer package that has it, and give it to every cloud engineer from the HR job title.
- **Done when:** The PR has 5 green checks and a plan that adds "IT - Cloud Engineering Apps" and takes AWS off "Nurse - Clinical Apps". You approved the PR and the `prod` deployment, the apply run is green, and Entra shows the new package and a nurse package with no AWS.

## Must already exist

- The governance PR (chapter 3 step 1) is applied: the Clinical catalog and four packages exist.
- The roster load is done (chapter 1, "Before the hire"): workers in Nursing and ICU have a hire date. Sam is not hired yet.
- The PR flow worked once (chapter 21, Day 0).
- Task B15 passed, with its step "chapter 19: the prepared and the camera change pass the PR checks" ([`ch19/rehearse.sh`](ch19/rehearse.sh)).
- In WSL: `terraform-docs` 0.25.1 (`lab/setup/install-wsl-tools.sh --check`) and `TERRAFORM_BIN` set.

## What changes, and why 16 files

The rule lives in four places, and a test holds each one to the others. A change to one file alone turns a required check red.

| File | What changes | Who writes it |
|---|---|---|
| `lab/terraform/modules/entitlement/variables.tf` | The new package `cloud_engineering`, "IT - Cloud Engineering Apps", groups `servicenow` and `aws`. AWS off the nurse package | You, on camera |
| `lab/iga/birthright-rules.json` | Department "Information Technology", job title "Cloud Engineer", job code `IT-CLOUD` get the new package | You, on camera |
| `lab/terraform/modules/entitlement/README.md` | The inputs list, made by `module-docs.sh` from `variables.tf` | A command, on camera |
| `lab/iga/access-catalog.json` | The catalog entry. `governance.tftest.hcl` checks that it agrees with `variables.tf` | Prepared |
| `lab/terraform/modules/entitlement/tests/governance.tftest.hcl` | Five packages, three of them birthright, AWS for cloud engineers only | Prepared |
| `lab/scripts/powershell/tests/Set-AutoAssignmentPolicies.Tests.ps1` | Three automatic policies; the Cloud Engineering rule | Prepared |
| `lab/scripts/powershell/02-Joiner.ps1` and `tests/02-Joiner.Tests.ps1` | The no-governance fallback gives a nurse no AWS group | Prepared |
| 8 documents and comments | `modules/entitlement` README table and `main.tf` comment, `envs/dev/outputs.tf`, `aws/main.tf` and `aws/README.md`, `docs/module-map.md`, `STAND-INS.md`, `your-turn/07` and `11` | Prepared |

"Prepared" means [`ch19/supporting.patch`](ch19/supporting.patch): the first run's change (PR #204), less the two files you type. The tests are written first, so they fail until you make the change. That is the point to show.

## The pull-request flow (this is the full form; other runbooks point here)

| Step | Where | Do | Why |
|---|---|---|---|
| P1 | [PC, WSL] VS Code terminal | `git fetch origin` then `git switch -c kan-<n>-<topic> origin/main` | One branch for one change. |
| P2 | VS Code | Edit the files the runbook names. Then run the local checks it names. | The code is the only place the rule lives. |
| P3 | VS Code terminal | `git add <the files>` then `git commit -m "KAN-<n>: <why>"` | The message says why. |
| P4 | [PC, WSL] | `bash lab/scripts/operator/github-bot/bot-gh push kan-<n>-<topic>` | The bot pushes. The apply gate accepts only a PR that the bot authored and merged. |
| P5 | WSL | `bash lab/scripts/operator/github-bot/bot-gh gh pr create --base main --head kan-<n>-<topic> --fill` | The PR author must be the bot, or the apply gate refuses. |
| P6 | GitHub > the PR > Checks | Wait for 5 green checks. | `terraform plan` ran as the read-only PLAN identity; Checkov and TruffleHog scanned the files; the mocked tests and Pester ran. |
| P7 | The PR > Conversation | Read the plan comment: plain words on top. | Approve what the plan says, not what you think the code does. |
| P8 | Files changed > Review changes | Approve > Submit review. In the browser only. | You are the code owner: no merge without you. |
| P9 | WSL | `bash lab/scripts/operator/github-bot/bot-gh gh pr merge <PR number> --squash` | The merge starts `terraform-apply`. |
| P10 | Actions > terraform-apply > the run | Within 60 minutes of the merge: read the `plan` job summary, then Review deployments > `prod` > Approve and deploy. | The second human gate: only this job gets the APPLY identity. It applies only a plan with the same fingerprint as the one you read. After 60 minutes it refuses: start a new run and review again. |
| P11 | The run summary | Read "what changed". Then check the result in the product. | Check the result in the product, not only in the log. |

Never click "Squash and merge" yourself, and never use a bypass. Who approves what, and the limits: [the approval rule](../../lab/pipelines/docs/3-why-a-public-repo.md#the-approval-rule).

## Steps

1. [PC, WSL] P1: `git fetch origin`, then `git switch -c kan-19-aws-access origin/main`. **LIVE (no camera)**
2. [PC, WSL] `git apply demo/walkdown/ch19/supporting.patch`, then `git add -A lab`, then `git commit -m "KAN-19: tests and docs for the cloud engineer package"`. → 14 files. If `git apply` refuses, stop: a file changed since the patch was made. Run task B15 again. **LIVE (no camera)**
3. [PC, WSL] `"$TERRAFORM_BIN" -chdir=lab/terraform/modules/entitlement init -backend=false`, then `"$TERRAFORM_BIN" -chdir=lab/terraform/modules/entitlement test`. → It fails: "All five packages exist" and the AWS assert. The tests ask for a package that is not there yet. **LIVE**
4. [PC] VS Code, `lab/terraform/modules/entitlement/variables.tf` (P2). In `nurse`: change the description to "Clinical apps for nursing staff (ServiceNow). …" and `group_keys` to `["servicenow"]`. After `icu`, add the `cloud_engineering` block. In the description comment, add the `cloud_engineering` line. The exact text is in [`ch19/camera.patch`](ch19/camera.patch). **LIVE**
5. [PC] VS Code, `lab/iga/birthright-rules.json`. Add the last profile: department "Information Technology", job title "Cloud Engineer", job code "IT-CLOUD", birthright "IT - Cloud Engineering Apps" (text in `ch19/camera.patch`). **LIVE**
6. [PC, WSL] `"$TERRAFORM_BIN" fmt -recursive lab/terraform`, then `bash lab/terraform/tools/module-docs.sh`. → `module docs: ok`, and the module README changes. **LIVE**
7. [PC, WSL] The test again: `"$TERRAFORM_BIN" -chdir=lab/terraform/modules/entitlement test`. → `26 passed, 0 failed`. **LIVE**
8. [PC, WSL] `git diff --stat` shows 3 files. `git add -A lab`, then `git commit -m "KAN-19: AWS access to cloud engineers, off nurses"` (P3). **LIVE**
9. P4 to P6, branch `kan-19-aws-access`. → 5 green checks. **LIVE**
10. P7. → Expect `Plan: 3 to add, 1 to change, 1 to destroy.` Added: the package `azuread_access_package.this["cloud_engineering"]` and its two group links (`groups["cloud_engineering.servicenow"]`, `groups["cloud_engineering.aws"]`). Changed: the nurse package's description. Destroyed: the link `azuread_access_package_resource_package_association.groups["nurse.aws"]`, the AWS group on "Nurse - Clinical Apps". In the plan each address starts with `module.entitlement[0].`. Read the `Plan:` line aloud. Any other line is drift from outside this change: read it before you approve. (Worked out offline on 2026-12-05 with a mocked `terraform test` of `modules/entitlement`: apply the old packages, then plan with `camera.patch`. Not yet seen in this tenant.) **LIVE**
11. P8 to P11. → The apply run is green. Its last step writes the automatic policies from `birthright-rules.json`, the Cloud Engineer policy among them. Nobody holds the package until Sam's hire. **LIVE**
12. [PC] Entra admin center > Identity Governance > Entitlement management > Access packages. → "IT - Cloud Engineering Apps" exists. Open "Nurse - Clinical Apps" > Resources. → No AWS app group. **LIVE**

## Say this (in your own words)

- The rule lives in four files: the package, the catalog, who gets it, and the test that holds them together. The tests came first and failed until I made the change. (`governance.tftest.hcl`)
- A pull request plans with the read-only PLAN identity. Of the pipeline's two identities, only APPLY writes, and only after my approval of the exact plan. Neither holds a stored secret. (ADR 0004)
- Other writers exist, and they are listed: HR-SYNC for HR data, the roots a person applies, the lab operator, and DC01 scripts. ([change record](../../lab/docs/change-record-outside-the-gate.md))
- The bot opens and merges the pull request; I approve it and the apply. Here I wrote the change myself, so my approval is a self-review. In production a second engineer approves. (ADR 0005, amendment 2026-12-05)
- In the first run, every plan showed six owner changes nobody made, because the owner was "whoever ran Terraform". Noise in a plan trains people to skim, so the owner is now fixed. (field note 7)
- This change ran twice for the first recordings (PR #200, #204) and was undone each time (#202, #206), so the rebuild could make it once, for real.
- The first plan comment from the PLAN identity is capture-log row E01. The first apply, E02, ran before the reviewer gate existed: the repo was private then. (E01, E02)

## If it goes wrong

- Step 2 refuses the patch: a file on `main` changed after 2026-12-05. Stop. Run `bash demo/walkdown/ch19/rehearse.sh`; it names the file. Make the patch again from PR #204 for that file.
- `module docs` check red on the PR: step 6 was skipped. Run it, commit, `bot-gh push` again.
- `terraform validate + test (mocked)` red: read its log. A mismatch between `access-catalog.json` and `variables.tf` means a name differs: use the names in this runbook exactly.
- Plan check red, no comment: read the job log; a sign-in error means bootstrap (chapter 21).
- Checkov fails: fix the file, commit, `bot-gh push` again. A new push needs a new approval.
- Apply refused, "authored by" or "merged by": the author or merger was not the bot. Open the PR again with `bot-gh`.
- Apply refused, "the reviewed plan is … s old": more than 60 minutes passed. Start a new run as the bot: `bot-gh gh api repos/ChromeData/contoso-health-identity-lab/dispatches -f event_type=apply-main`. Read the new plan, approve again. Do not click Run workflow yourself: you then started the run, and "Prevent self-review" stops your approval.
- Apply run red at "Set who gets each automatic access package", "NONE has employeeHireDate": the roster load was not done. The Terraform part is live. Do the roster load, then start a new run as the bot (the line above).

## Undo

A second PR: `git revert <merge commit>` on a new branch, then P4 to P11.
