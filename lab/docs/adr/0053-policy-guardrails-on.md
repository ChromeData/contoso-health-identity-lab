# ADR 0053: Turn the policy guardrails on: Audit, read, fix by pull request, then one Deny

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** Accepted (lab), 2026-12-05. BUILT and tested with mocks, not run: the rollout stages (`modules/azure-guardrails/tests/rollout.tftest.hcl`, 5 runs), the alerts (`modules/policy-guardrail-alerts`, 4 runs). The guardrails themselves were built and plan-tested against the first subscription (capture log E106, no apply).
- **Date:** 2026-12-05
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.

## Context

`modules/azure-guardrails` holds two Azure Policy guardrails (no new standing Owner; Key Vaults keep deletion protection). It is built, tested and off. A guardrail nobody switched on protects nothing; a guardrail switched straight to Deny can break the pipeline. The chapter shows the safe way, and what it costs.

## Options considered

| Option | Against |
|---|---|
| Straight to Deny | One wrong rule refuses the pipeline's own writes; the Owner rule's PIM behaviour is not tested (module README) |
| Audit forever | Finds problems, stops nothing |
| **Audit, read the results, fix one finding by PR, then Deny one rule** | Takes two sessions; the compliance scan is not instant |

## Decision

1. **Audit first, both guardrails** (`enable_azure_guardrails = true` in `envs/bootstrap`, a person applies; policy writes need more than the pipeline's Contributor). The cost-owner tag policy of chapter 33 goes on in the same apply.
2. **Read the compliance result** (`az policy state summarize`, portal Policy > Compliance).
3. **Fix one finding through a pull request.** The expected first finding is the tag policy: resources without `cost-owner`. The fix is one line in `lab.tfvars` (`tags`), through the normal PR flow. The guardrails themselves may show no finding in a fresh tenant: that is a result too, and the runbook says so instead of making one up.
4. **One rule to Deny:** Key Vault deletion protection. The lab's own vault has purge protection on, so the pipeline keeps working (the rollout test replays both requests). The Owner rule stays Audit: whether a PIM activation of Owner is judged by it is not tested.
5. **Show the refusal:** `az keyvault create` without purge protection, refused with `RequestDisallowedByPolicy` and the assignment's message. Nothing is created, so it costs nothing.
6. **Alarms:** activity-log alerts on assignment delete, assignment change and every Deny (`modules/policy-guardrail-alerts`).

## Consequences

- **Cost: $0.** "There are no charges for using Azure Policy on Azure resources" (Azure Policy pricing, 2026-12-05). Machine configuration on Arc servers is $6 a server a month; the lab uses none. Activity-log alerts have no per-rule charge (the `modules/dc-vm` pattern). The refused vault is never created.
- **Needs:** an Owner of the subscription for the bootstrap apply; the resource provider `Microsoft.PolicyInsights` registered for compliance data (check with `az provider show -n Microsoft.PolicyInsights`); the two Owner object ids for the allowed list.
- **Time:** a new assignment is not evaluated at once. Start an on-demand scan (`az policy state trigger-scan`); its duration is not measured here.
- **Any Owner can still delete the assignments.** The delete alert makes that loud; it does not prevent it.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| Compliance after Audit | `az policy state summarize` | Numbers written in the ticket, per assignment |
| The fixed finding | Same, after the PR and a new scan | The tag finding count falls; what is left (resources Terraform does not own) is listed |
| The refusal | `az keyvault create` output; activity log | `RequestDisallowedByPolicy`; one `ala-policy-deny` alert |
| The pipeline under Deny | The next `envs/dev` apply | Green |

## Sources (checked 2026-12-05)

1. Azure Policy pricing: https://azure.microsoft.com/en-us/pricing/details/azure-policy/
2. Azure Policy definition structure, policy rule (comparisons, `exists`): https://learn.microsoft.com/en-us/azure/governance/policy/concepts/definition-structure-policy-rule
3. `modules/azure-guardrails` README (Audit then Deny; the PIM question; who applies)
