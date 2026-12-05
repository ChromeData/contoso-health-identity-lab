# 34. Policy guardrails on

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Day 16 (part 1, 1 h) · Day 17 (part 2, 1 h) · cost: $0 (Azure Policy on Azure resources has no charge; the refused vault is never created)

Status: built and tested with mocks, not run in a tenant ([ADR 0053](../../lab/docs/adr/0053-policy-guardrails-on.md)).

## Ticket (open it first)

- **Summary:** Ch34: turn on the Azure Policy guardrails in Audit, fix one finding by PR, move one rule to Deny and show the refusal
- **Priority:** Medium
- **Request:** Assign the two guardrails and the tag policy in Audit, read the compliance result, fix one finding through a pull request, then set the Key Vault rule to Deny and show a request it refuses.
- **Done when:** The compliance numbers before and after the fix are in the ticket; a `RequestDisallowedByPolicy` refusal and its alert are shown; the next `envs/dev` apply is green.

## Must already exist

Chapter 21 (bootstrap), chapter 33 (`modules/cost-guardrails` merged). You are an Owner of the subscription. `az provider show -n Microsoft.PolicyInsights --query registrationState` says `Registered` (else `az provider register -n Microsoft.PolicyInsights`).

## Steps

1. [PC, WSL] `envs/bootstrap/terraform.tfvars`: `enable_azure_guardrails = true`, `enable_cost_tag_policy = true`, `owner_allowed_principal_ids` = the two ids from `az role assignment list --scope /subscriptions/<id> --role Owner --query "[].principalId" -o tsv`. **LIVE**
2. [PC, WSL] Targeted plan: `-target=module.azure_guardrails -target=module.cost_tag_policy`. → 6 to add, every effect `Audit`. Apply. **LIVE**
3. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-34-alerts`: `enable_policy_guardrail_alerts = true`. → 3 activity-log alerts. **LIVE**
4. [PC, WSL] `az policy state trigger-scan`, then `az policy state summarize --query "policyAssignments[].{a:policyAssignmentId, nc:results.nonCompliantResources}"`. → Numbers per assignment. Write them in the ticket. **LIVE**
5. [PC] Portal > Policy > Compliance > `lab-cost-owner-tag`. → The untagged resources. If the two guardrails show 0: say so; a clean result is a result. **LIVE**
6. Day 17 [PC] PR flow, branch `kan-34-tags`: in `lab.tfvars`, add `cost-owner = "identity-platform"` to `tags`. → Plan: tag changes only, 0 to destroy. Merge and apply. Scan again (step 4). → The count falls; list what is left (resources Terraform does not own). **LIVE**
7. [PC, WSL] `envs/bootstrap`: `keyvault_protection_effect = "Deny"`, targeted plan (1 to change, the assignment now says "(Deny)"), apply. **LIVE**
8. [PC, WSL] `az keyvault create -n kv-deny-test-<suffix> -g rg-lab-sandbox -l eastus2` (no purge protection). → `RequestDisallowedByPolicy` with "Key Vaults in this lab keep soft delete and purge protection on". Nothing is created. **LIVE**
9. [PC] Azure Monitor > Alerts. → `ala-policy-deny` fired (activity-log alerts can take a few minutes). Then start a new apply run as the bot, `bash lab/scripts/operator/github-bot/bot-gh gh api repos/ChromeData/contoso-health-identity-lab/dispatches -f event_type=apply-main`, and approve it (P10 in [19](19-change-access-with-code.md)). Do not click Re-run yourself: "Prevent self-review" then stops your approval. → Green: the lab vault has purge protection. **LIVE**

## Say this (in your own words)

- Audit first, read, then Deny one rule. Policy only judges new and changed resources, so nobody loses access they already have. (`modules/azure-guardrails` README, ADR 0053)
- The old Owner rule I ported compared the role id with `equals` on the short form; a real assignment id carries the subscription in front, so it never matched. The test replays the real id. (`azure-guardrails` README, E106)
- Azure Policy on Azure resources costs nothing, and the refused vault was never created, so this chapter costs $0. (Azure Policy pricing, ADR 0053)

## If it goes wrong

- Compliance stays "Not started": the scan is still running, or Policy Insights is not registered. Wait, scan again.
- The `envs/dev` apply is refused under Deny: a vault in the code has no purge protection. Set it back to Audit (step 7 reversed), fix the code by PR, then Deny again.
- The plan wants to change the Owner rule too: you changed `standing_owner_effect`. It stays `Audit`.

## Undo

Bootstrap: `keyvault_protection_effect = "Audit"`, then `enable_azure_guardrails = false` and `enable_cost_tag_policy = false`, apply. PR `enable_policy_guardrail_alerts = false`. The tag stays: it does no harm.
