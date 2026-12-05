# How this code is reviewed and checked

**In short.** Each change to this repo goes through a gated change process on GitHub. The process has a pull request, five required automated checks, an approval by the code owner, and, for the Entra ID and Azure tenant, a second approval of the exact plan before the apply.
The pipeline holds no stored cloud secret. It signs in with OpenID Connect (OIDC) federation.
This is a reviewed and gated process with one human reviewer, the owner. It is not independent peer review, and no third party has audited the code.

Facts on this page were read from GitHub with read-only API calls on 2026-12-05. The settings snapshot is [`security-settings.json`](../pipelines/ruleset/security-settings.json).

## Controls

| Control | What it stops | Where it is enforced | Proof you can open |
|---|---|---|---|
| Review before merge | A change that nobody approved | Ruleset `main-protection`: pull request required, 1 approval from the code owner ([`CODEOWNERS`](../../.github/CODEOWNERS)), a new push dismisses an old approval, no bypass. The AI agents author and merge as the lab's GitHub App bot, `contoso-health-lab-bot[bot]`. The owner, `ChromeData`, approves. Once `APPLY_BOT_LOGIN` is set, the owner never merges ([Who is who](../pipelines/docs/3-why-a-public-repo.md)) | [Ruleset export](../pipelines/ruleset/main-protection.json); [PR #310](https://github.com/ChromeData/contoso-health-identity-lab/pull/310): bot authored, `ChromeData` approved, bot merged |
| Required status checks | A merge with a failed check | Ruleset `main-protection`: `terraform plan`, `checkov (IaC scan)`, `trufflehog (secret scan)`, `terraform validate + test (mocked)`, `Pester + PSScriptAnalyzer + shell tests` | [Ruleset export](../pipelines/ruleset/main-protection.json) |
| Static analysis of the Terraform | Insecure resource settings | Checkov, job `checkov` in [`terraform-plan.yml`](../../.github/workflows/terraform-plan.yml); results go to code scanning. Each skipped check has a written reason in the code | [Run 45550042893](https://github.com/ChromeData/contoso-health-identity-lab/actions/runs/45550042893/job/138988834324); 0 open code scanning alerts ([snapshot](../pipelines/ruleset/security-settings.json)) |
| Proof that the scanners work | A scanner that passes everything | Job `scanner-positive-control` in [`lab-tests.yml`](../../.github/workflows/lab-tests.yml): Checkov and TruffleHog must fail on a bad file and pass its clean twin. Runs on each PR; it is not one of the five required checks | [Self-test](../pipelines/scanner-selftest/selftest.sh); [run](https://github.com/ChromeData/contoso-health-identity-lab/actions/runs/47021322735/job/143963462863) |
| Secret scanning | A committed credential | TruffleHog on each PR (required). GitHub secret scanning and push protection (repository settings) | [Run](https://github.com/ChromeData/contoso-health-identity-lab/actions/runs/45550042893/job/138988772947); [snapshot](../pipelines/ruleset/security-settings.json): both `enabled` |
| Dependency updates | Old actions and providers with known flaws | [`dependabot.yml`](../../.github/dependabot.yml): weekly PRs for actions and Terraform providers, no major versions. Dependabot security updates on (repository setting). Each update is a normal PR with the same checks | [PR #305](https://github.com/ChromeData/contoso-health-identity-lab/pull/305) |
| Tests | Code that does not do what it says | [`lab-tests.yml`](../../.github/workflows/lab-tests.yml): `terraform validate` and mocked `terraform test` in each folder; Pester and PSScriptAnalyzer for PowerShell | [Run 47021322735](https://github.com/ChromeData/contoso-health-identity-lab/actions/runs/47021322735); test counts (arrives with the Terraform pull request on Day 0) |
| Plan read before an apply | An apply that differs from what was read | [`terraform-plan.yml`](../../.github/workflows/terraform-plan.yml) posts the plan on the PR. [`terraform-apply.yml`](../../.github/workflows/terraform-apply.yml) plans again and refuses the apply unless the plan has the same fingerprint as the reviewed plan, made less than 60 minutes before | [Apply run 43988431533](https://github.com/ChromeData/contoso-health-identity-lab/actions/runs/43988431533) |
| Apply approval gate | An apply that nobody approved | Environment `prod`: required reviewer `ChromeData`, "Prevent self-review" on, administrators cannot bypass, `main` only. Only `prod` can reach the write identity | [Snapshot](../pipelines/ruleset/security-settings.json); [apply run](https://github.com/ChromeData/contoso-health-identity-lab/actions/runs/43988431533) |
| No stored cloud secret | A stolen pipeline password or key | OIDC federation to Entra ID ([OIDC trust](../pipelines/docs/2-oidc-trust.md)). The client ids are variables, not secrets. 0 stored secrets in Actions, Dependabot and `prod` | [Snapshot](../pipelines/ruleset/security-settings.json) |
| Pinned actions | A changed third-party action | Each `uses:` (47 of 47) points at a full commit SHA ([rationale](../pipelines/docs/4-sha-pinning.md)). The default workflow token is read-only and cannot approve PRs | The workflow files in [`.github/workflows`](../../.github/workflows) |
| AI review | Nothing by itself | [`ai-review.yml`](../../.github/workflows/ai-review.yml) sends the Terraform diff to an Azure OpenAI model and posts its comments on the PR. It is advisory, it is not a required check, and it does not replace a person | [PR #299 comment](https://github.com/ChromeData/contoso-health-identity-lab/pull/299#issuecomment-6933500423) |
| Code scanning of scripts (planned, not turned on) | Flaws in Python, JavaScript and workflow files | CodeQL, advisory. A trial run on 2026-12-05 gave 32 results (30 high, 2 medium). The 3 that were checked were false positives. The workflow is added after the other results are triaged | Not yet |
| OpenSSF Scorecard (added, not run yet) | Weak repository practices that nobody measured | [`scorecard.yml`](../../.github/workflows/scorecard.yml), the official example, results to code scanning, published | The score appears at `scorecard.dev/viewer/?uri=github.com/ChromeData/contoso-health-identity-lab` after the first run on `main` |
| Ruleset drift check | A ruleset changed by hand without a record | [`check-ruleset.py`](../pipelines/ruleset/check-ruleset.py) compares the live ruleset with the export. The owner runs it; it is not in CI | Run it: `python3 lab/pipelines/ruleset/check-ruleset.py` |

**Current limits (2026-12-05).** The Azure subscription is off since 2026-11-26.
- The required `terraform plan` check cannot read its settings from Key Vault, so it fails closed. A PR that changes Terraform cannot merge ([run 47038798391](https://github.com/ChromeData/contoso-health-identity-lab/actions/runs/47038798391)).
- The AI review cannot reach its model.

**Exceptions on record.** 14 applies ran from unmerged branches (2026-11-05 to 2026-11-08). 3 PRs merged with a rule bypass (2026-11-15 and 2026-11-16). Each one is in the [change record](change-record-outside-the-gate.md). Code-owner approval is required since PR #274 (2026-11-10); before that, a PR needed 0 approvals.

**Other scanners considered.**
- **Trivy (`trivy config`, 0.77.0) on `lab/terraform`:** 5 findings. 4 are trade-offs that the Checkov skips already explain (customer-managed keys and access logs on the AWS placeholder bucket and the evidence store). 1 is a false positive: the operator role's `NotActions` remove `Microsoft.Authorization/*/Write`. Trivy adds nothing new, so there is no Trivy workflow.
- **CodeQL:** CodeQL supports Python, JavaScript and GitHub Actions workflows, but not PowerShell, shell or HCL. Before this, no tool scanned the Python, JavaScript or workflow files, so CodeQL adds coverage. It is not turned on yet: its first results must be triaged first.
  The 29 local results are not triaged. 3 rules were spot-checked, and their results are false positives: the printed text holds no secret, the password is masked, or SHA-1 is required for the JWT `x5t` header.

## What this does not prove

- The owner is the only human reviewer. An AI coding assistant wrote most of the code ([How this lab was built](platform-details.md#how-this-lab-was-built)). The owner approved it but did not review every line. This is a reviewed and gated change process, not independent peer review.
- When the owner writes a change himself (as in the walk-down's chapter 19), his PR approval is a self-review. GitHub accepts it because the bot opened the PR. The bot is a second account, not a second person.
- The bot's key, the AI agents and the owner's own GitHub sign-ins are on one PC. An agent that can use the owner's `gh` login or browser session can approve as the owner. The step against it (sign `gh` out after setup, approve only in the browser) is a procedure, not a control. The full rule: [The approval rule](../pipelines/docs/3-why-a-public-repo.md#the-approval-rule).
- No third party has audited the code or the tenant.
- A scanner pass is not a proof of correctness. Checkov and TruffleHog find known patterns only, and 42 Checkov checks are skipped with written reasons.
- The tests mock the providers. The tenant evidence shows behaviour ([`capture-log.csv`](../evidence/capture-log.csv)), not the tests.
- The settings snapshot shows the state on 2026-12-05. A setting can change later; `check-ruleset.py` checks the ruleset only.

## How to say it

**One sentence.**
I built the lab with an AI coding assistant; a change merges only through a pull request with five required checks (Terraform plan, mocked tests, Checkov, TruffleHog, PowerShell analysis) and my approval as code owner, and a pipeline apply to the tenant needs my second approval of the exact plan, with no stored cloud secrets.

**Three sentences.**
I built the lab with an AI coding assistant, and I am the code owner who approves each pull request. Each change runs five required checks (Terraform plan, mocked tests, Checkov, TruffleHog, PowerShell analysis), and a self-test proves that the scanners fail on a bad file. A pipeline apply needs my second approval of the exact plan in a protected GitHub environment and signs in with OIDC, so no cloud secret is stored; there was no independent review or audit, and the exceptions are on record.

**Tool names.**
GitHub rulesets, CODEOWNERS, GitHub Actions, GitHub Environments (required reviewer), OIDC workload identity federation (Microsoft Entra ID), Terraform test with mock providers, Checkov, TruffleHog, PSScriptAnalyzer, Pester, GitHub secret scanning with push protection, Dependabot, SHA-pinned actions, Azure OpenAI advisory review. After its first run on `main`: OpenSSF Scorecard. Planned: CodeQL.
