# ADR 0040: The AI agent's first permission, its runtime and its end date

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** Accepted (lab). BUILT: `modules/agent-runtime` (behind `enable_agent_runtime`, off), the runtime `lab/agents/access-review-assistant/agent.mjs` and its workflow `.github/workflows/agent-runtime.yml`, the alarm `lab/kql/agent-graph-call-outside-scope.kql`; tested offline with mocks only (`terraform test` 11 of 11, `node --test` 7 of 7, KqlLite rows 6 of 6, emulator cases written, not run). Not run in a tenant: no agent identity exists yet (ADR 0018, `enable_agent_identity` is off). Results below are "fill after running".
- **Date:** 2026-12-05
- **Builds on:** ADR 0018 (owners, sponsor, `New-AgentIdentity.ps1`), ADR 0004 (GitHub OIDC for the pipeline)
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.

## Context

ADR 0018 made the agent an identity only: a blueprint and an agent identity with a sponsor, and no permission. An agent that does nothing proves little. To show identity for AI agents, the lab needs the agent to act, with the same controls as any other non-human identity: least privilege, a credential with no stored secret, an owner and a sponsor, an end date, and an alarm when it acts outside its scope.

What Microsoft offers (read on 2026-12-05):

- **Microsoft Entra Agent ID** (blueprints, agent identities, their tokens) "is available for all Microsoft Entra customers". The Graph create calls are in v1.0. The admin-center wizard is still labelled "(Preview)".
- **Security features for agents** need **Microsoft Agent 365**: Conditional Access for agents, ID Protection for agents, and ID Governance for agents (access packages for agent identities, sponsors as approvers, sponsor tasks in Lifecycle Workflows, custom agent lifecycle policies). Agent 365 is a paid per-user licence ($15 a user a month, yearly). It is in Microsoft 365 E7 and is an add-on to E5. The Frontier preview needs at least one Microsoft E7 licence. No public Microsoft page documents a free Agent 365 trial that a new E5-trial tenant can start.
- **The default Agent ID inactivity policy** needs no licence (preview): 60 days without activity, the sponsors and owners are told; 90 days, the agent is disabled.
- **Workload identities (service principals):** Conditional Access for workload identities needs Workload ID Premium. The pricing page shows no free trial.
- **Microsoft Graph activity logs** need Entra ID P1 or P2.

## Options considered

**Where the agent runs (it needs a token with no stored secret):**

1. **An Azure host with the user-assigned managed identity** that ADR 0018 already created (`uami-agent-runtime`), for example an Azure Function. Rejected for the walk-down: it is the production shape, but it adds an Azure resource and a cost line to a $30 guard that is already used.
2. **A certificate on the blueprint, key on the PC.** Rejected: Learn allows it "for local development and testing", but the private key is a stored credential.
3. **A GitHub Actions job with a federated credential on the blueprint (chosen).** GitHub issues a short-lived OIDC token to the job. The blueprint trusts exactly one environment of this repository. Actions minutes are free for a public repository. The lab already trusts GitHub OIDC for its pipeline (ADR 0004).

**How access ends:**

1. **An access package for the agent identity with an expiry, the sponsor notified** (Microsoft's design). Rejected: needs Agent 365. Not run.
2. **An access review of the agent.** Rejected: reviews of app permissions held by agents also need Agent 365.
3. **An end date in code (chosen).** The grant exists only while the plan time is between `grant_starts_on` and `grant_expires_on`, at most 90 days. From the end date the plan removes it. Renewal is a pull request that moves the date, and the sponsor says yes in the PR. A plan in the last 14 days prints a warning. The default inactivity policy is the backstop.

**Which permission:** `AccessReview.Read.All`, the one read the scenario needs. A second read from a short allow-list is possible; a write or Tier-0 permission is refused at plan and needs a new ADR.

## Decision

| Control | Rule | Where |
|---|---|---|
| Identity | Blueprint and agent identity, sponsor Grace Mwangi (nurse manager), owners `adm-ava.lin` and `adm-mei.tanaka` | ADR 0018, `New-AgentIdentity.ps1` |
| Least privilege | One Graph application permission on the AGENT IDENTITY, never on the blueprint | `modules/agent-runtime` |
| Credential | Federated credential on the blueprint: issuer `token.actions.githubusercontent.com`, subject `repo:OWNER@ID/REPO@ID:environment:agent-runtime`, audience `api://AzureADTokenExchange`. No secret, no certificate | output `agent_runtime_fic_request` |
| Human in the loop | The `agent-runtime` environment has a required reviewer, so each run waits for a person | GitHub environment setting |
| Token | Two steps (Learn, autonomous app flow): T1 as the blueprint with `fmi_path`, then the Graph token as the agent with T1 as its assertion | `agent.mjs` |
| Self-check | The runtime refuses to call Graph if its token is for another app or carries a role outside the allow-list | `agent.mjs` (exit 3) |
| End date | At most 90 days; removed by the plan on the end date; 14-day warning | `grant_expires_on` |
| Inventory | Listed in the NHI standard table and in `lab/iga/nhi-owners-identity-additions.json` | |
| Alarm | Any Graph call by the agent outside its path, or any write | `agent-graph-call-outside-scope.kql` |
| Backstop | Default Agent ID inactivity policy on (no licence) | Entra admin center, tenant step |

## Consequences

- **Not run: needs Microsoft Agent 365.** Conditional Access for agents (block the agent from anywhere but the GitHub runner), access packages and expiry notifications for agents, sponsor tasks in Lifecycle Workflows. Built here instead: the end date in code and a detective alarm. An alarm sees the call after it happens; Conditional Access would stop the token.
- **The alarm is late.** Graph activity logs arrive in about 30 minutes, up to 2 hours (Learn).
- **The token lifetime is Entra's default**, 60 to 90 minutes for an access token. The NHI standard asks for 1 hour (N7). The runtime reports the real lifetime; the job ends in under 5 minutes.
- **Whoever can change the workflow on the trusted environment can act as the agent.** The environment reviewer and the branch rules are the gate, as for the APPLY identity.
- **verify (first run):** the blueprint accepts a GitHub-issued federated credential (Learn shows a managed-identity credential and documents AWS and Google federation for agents); `azuread_app_role_assignment` accepts an agent identity as principal; `ServicePrincipalId` in Graph activity logs is the agent identity's id.

## How it is measured

Fill after running.

| Measure | Source | Target |
|---|---|---|
| In-scope call | `agent-run.json` | 200 |
| One step outside | `agent-run.json` | 403 `Authorization_RequestDenied` |
| Alarm on the 403 | Sentinel incident | 1 Medium alert within 2 h |
| Secrets on the blueprint | Entra > the blueprint > Certificates and secrets | 0 |
| Permission after the end date | `terraform plan` on the end date | Removed |

## Revisit trigger

- The lab gets Agent 365, or Microsoft documents a free trial of it: move the end date to an access package with the sponsor as approver, and add a Conditional Access policy for the blueprint.
- The agent needs a second permission or any write.
- The agent moves to Azure: use the managed identity of ADR 0018.

## Amendment (2026-12-05, second review)

- **One person in the loop, in the lab.** The owner starts each run and approves it as the environment's required reviewer. That shows the mechanics, not two people. In production the environment turns on GitHub's "Prevent self-review" and names a second reviewer.
- **The end date:** the module allows at most 90 days; runbook 25 sets 30.
- **The alarm deploys** with `enable_identity_additions_detections = true`. Runbook 31 step 14 sets it (Day 14), before this chapter (Day 16); runbook 25 sets it if 31 is dropped.
- **No UAMI.** Runbook 25 uses `-SkipFederatedCredential`, which does not need the ADR 0018 managed identity, so `enable_agent_identity` is not applied.

## Evidence

- `lab/terraform/modules/agent-runtime/` and `tests/agent_runtime.tftest.hcl`
- `lab/agents/access-review-assistant/agent.mjs`, `tests/agent.test.mjs`
- `.github/workflows/agent-runtime.yml`
- `lab/kql/agent-graph-call-outside-scope.kql`, `lab/scripts/monitoring/tests/IdentityAdditions.Tests.ps1`, `lab/monitoring/kusto-harness/cases/agent-graph-call-outside-scope.json`
- `demo/walkdown/25-identity-for-ai-agents.md`

## Sources (Microsoft Learn and Microsoft pages, read 2026-12-05)

- "What is Microsoft Entra Agent ID?" (updated 2026-11-17): https://learn.microsoft.com/en-us/entra/agent-id/what-is-microsoft-entra-agent-id ("Agent ID is available for all Microsoft Entra customers"; "Extending Microsoft Entra security features to agents requires Microsoft Agent 365")
- "Conditional Access for Agents in Microsoft Entra" (updated 2026-10-07): https://learn.microsoft.com/en-us/entra/identity/conditional-access/agent-id (Microsoft 365 E7, or Agent 365 with Entra ID P1 or E3)
- "Governing Agent identities and access" (updated 2026-11-17): https://learn.microsoft.com/en-us/entra/id-governance/agent-id-governance-overview
- "Microsoft Entra ID Governance licensing fundamentals" (updated 2026-11-17): https://learn.microsoft.com/en-us/entra/id-governance/licensing-fundamentals (agent rows: Agent 365 or E7 only; default inactivity policy: all licences)
- "Microsoft Entra Agent ID default inactivity policy" (updated 2026-10-30): https://learn.microsoft.com/en-us/entra/id-governance/agent-default-inactivity-policy ("No license is required"; 60 / 90 / 455 days; preview)
- "Agent autonomous app OAuth flow" (updated 2026-11-17): https://learn.microsoft.com/en-us/entra/agent-id/agent-autonomous-app-oauth-flow
- "Create an agent identity blueprint" (updated 2026-11-17): https://learn.microsoft.com/en-us/entra/agent-id/create-blueprint (credential options; wizard "(Preview)")
- "Choose an integration path for an agent" (updated 2026-11-17): https://learn.microsoft.com/en-us/entra/agent-id/choose-agent-integration-path (workload identity federation for agents)
- "Preview Agent 365 features through the Frontier program" (updated 2026-12-01): https://learn.microsoft.com/en-us/microsoft-agent-365/frontier ("at least one license of Microsoft E7")
- Microsoft Agent 365 product page: https://www.microsoft.com/en-us/microsoft-agent-365 ($15 a user a month, yearly; no trial shown)
- "Access Microsoft Graph activity logs" (updated 2026-11-25): https://learn.microsoft.com/en-us/graph/microsoft-graph-activity-logs-overview (Entra ID P1 or P2)
- Microsoft Entra pricing: https://www.microsoft.com/en-us/security/business/microsoft-entra-pricing (Workload ID $3, no trial shown)
