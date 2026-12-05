# 35. The tenant's settings as tests

Day 17 · 1.5 h · cost: $0 (GitHub Actions on a public repo; read-only Graph calls)

Status: built and tested with mocks, not run in a tenant ([ADR 0054](../../lab/docs/adr/0054-tenant-settings-as-tests.md)).

## Ticket (open it first)

- **Summary:** Ch35: the tenant's settings as tests in the pipeline: Maester's published baseline and the lab's own rules, with one deliberate drift caught
- **Priority:** Medium
- **Request:** Run six Maester tests and the four Contoso intent checks against the live tenant, read-only, with the pipeline's no-secret sign-in. Make one drift by hand, show both suites catch it, and undo it the right way.
- **Done when:** One green run, one red run that names CA001, and one green run after the fix are linked in the ticket.

## Must already exist

Chapters 7, 8 and 20 (config-drift enabled, its federated credential working). Repo Variable `BREAK_GLASS_GROUP_ID` = the object id of Break-Glass-Admins (Settings > Secrets and variables > Actions > Variables). The `tenant-tests` workflow merged and disabled.

## Steps

1. [PC] VS Code: [`lab/tenant-tests/fixtures/tenant-drift.json`](../../lab/tenant-tests/fixtures/tenant-drift.json) and [`ContosoTenant.psm1`](../../lab/tenant-tests/ContosoTenant.psm1). Run `Invoke-Pester ./lab/tenant-tests/tests -Output Detailed`. → 17 passed; the drift fixture fails CT.01, CT.02 and CT.04. **LIVE (offline)**
2. [PC] GitHub > Actions > tenant-tests > Enable workflow > Run workflow (main). → Green. Summary: Maester 6, Contoso 4 of 4. Note any Maester test "skipped" for a permission. **LIVE**
3. [PC] The deliberate drift: Entra > Conditional Access > CA001 > Users > Exclude: remove Break-Glass-Admins. Save. Write the time in the ticket. **LIVE**
4. [PC] Run workflow again. → Red. CT.01: "CA001 - Require MFA for all users (enabled) does not exclude Break-Glass-Admins". MT.1005 fails too. **LIVE**
5. [PC, WSL] Undo it the right way, from the code: start a new `terraform-apply` run of `main` as the bot, `bash lab/scripts/operator/github-bot/bot-gh gh api repos/ChromeData/contoso-health-identity-lab/dispatches -f event_type=apply-main`. Then the run > Review deployments > Approve (P10 in [19](19-change-access-with-code.md)). Do not click Re-run or Run workflow yourself: you then started the run, and "Prevent self-review" stops your approval. → Plan: CA001 1 to change (the exclusion comes back). Never put it back in the portal. **LIVE**
6. [PC] Run workflow. → Green. The next night's `config-drift` also shows the change in its history. **LIVE**
7. [PC] If a Maester test was skipped for a permission: write the read-only role in the ticket; it goes into `extra_plan_graph_roles` in a later bootstrap apply. **LIVE**

## Say this (in your own words)

- Three checks, three questions: config-drift asks "did it change?", Maester asks "does it meet a published baseline?", my CT checks ask "does it do what the lab says?". (ADR 0021, ADR 0054)
- Maester is MIT-licensed and runs read-only; my workflow signs in like the drift job, through GitHub's OIDC token, with no secret stored anywhere. (ADR 0054, ADR 0004)
- I left out Maester's "security defaults enabled" test on purpose: the lab replaces security defaults with Conditional Access, and a test that always fails teaches people to ignore red. (ADR 0054)

## If it goes wrong

- Red at "Azure login": AADSTS700213, the bootstrap is missing the main-branch credential. `after-signup.sh --yes --only=B`. (field note 5)
- "BREAK_GLASS_GROUP_ID is not set": add the repo Variable.
- `Get-ContosoTenantState` says "Expected exactly one group": the group was renamed. Fix the name, not the check.
- Step 5 plan shows no change: the drift was made on another policy, or Terraform ignores that field. Read the plan; never fix it in the portal.

## Undo

Disable `tenant-tests` again after the tear-down (as for `config-drift`, B6).
