# 19. Change access with code

Day 9 · 40 min · cost: $0 (one apply, no new Azure resource)

## Ticket (open it first)

- **Summary:** Ch19: move AWS access from the nurse package to a cloud engineer package
- **Priority:** High
- **Request:** Nurses do not use AWS. Take AWS off the nurse access package, add a cloud engineer package that has it, and give it to every cloud engineer from the HR job title.
- **Done when:** The PR plan shows the two package changes, you approved the apply, and Entra shows the new package and a nurse package with no AWS.

## Must already exist

Chapter 3 (packages applied, governance trial on). The PR flow from chapter 21 worked once.

## The pull-request flow (this is the full form; other runbooks point here)

| Step | Where | Do | Why |
|---|---|---|---|
| P1 | [PC] VS Code terminal | `git fetch origin` then `git switch -c kan-19-aws-access origin/main` | One branch for one change. |
| P2 | VS Code | Edit [`lab/terraform/modules/entitlement/variables.tf`](../../lab/terraform/modules/entitlement/variables.tf): AWS out of the nurse package, the new package in. | The code is the only place the rule lives. |
| P3 | VS Code terminal | `git commit -am "KAN-19: AWS access to cloud engineers, off nurses"` | The message says why. |
| P4 | [PC] Git Bash | `bot-gh push kan-19-aws-access` | The bot pushes, so you are free to approve (the most recent push must not be yours). |
| P5 | Git Bash | `bot-gh gh pr create --base main --head kan-19-aws-access --fill` | The PR author must be the bot, or the apply gate refuses. |
| P6 | GitHub > the PR > Checks | Wait for 5 green checks. | `terraform plan` ran as the read-only PLAN identity; Checkov and TruffleHog scanned the files. |
| P7 | The PR > Conversation | Read the plan comment: plain words on top. | Approve what the plan says, not what you think the code does. |
| P8 | Files changed > Review changes | Approve > Submit review. | You are the code owner: no merge without you. |
| P9 | Git Bash | `bot-gh gh pr merge <PR number> --squash` | The merge starts `terraform-apply`. |
| P10 | Actions > terraform-apply > the run | Review deployments > `prod` > Approve and deploy. | The second human gate: only this job gets the APPLY identity. |
| P11 | The run summary | Read "what changed". Then Entra admin center > Identity Governance > Entitlement management > Access packages. | Check the result in the product, not only in the log. |

Never click "Squash and merge" yourself, and never use a bypass.

## Steps

Do P1 to P11. Then open the nurse package > Resources. → No AWS app. **LIVE**

## Say this (in your own words)

- A pull request plans with a read-only identity; only the approved `prod` job can write, and neither holds a stored secret. (ADR 0004)
- In the first run, every plan showed six owner changes nobody made, because the owner was "whoever ran Terraform". Noise in a plan trains people to skim, so the owner is now fixed. (field note 7)
- The first plan comment and the first approved apply are rows E01 and E02 of the capture log. (E01, E02)

## If it goes wrong

- Plan check red, no comment: read the job log; a sign-in error means bootstrap (chapter 21).
- Checkov fails: fix the file, commit, `bot-gh push` again. A new push needs a new approval.
- Apply refused: author or merger was not the bot. Open the PR again with `bot-gh`.

## Undo

A second PR: `git revert <merge commit>` on a new branch, then P4 to P11.
