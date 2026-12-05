# 25. Identity for AI agents

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Day 16 · 1 h 30 min · cost: $0 (Entra Agent ID, free for every Entra tenant; Graph activity logs need Entra ID P1, in the E5 trial; GitHub Actions free on a public repository)

Status: built and tested with mocks, not run in a tenant ([ADR 0040](../../lab/docs/adr/0040-agent-identity-runtime-and-first-permission.md)).

## Ticket (open it first)

- **Summary:** Ch25: the AI agent gets one read permission, a runtime with no secret, an end date and an alarm
- **Priority:** High
- **Request:** Give "Contoso Access Review Assistant" its own token from a GitHub job, one Graph read that ends in at most 90 days (this run sets 30), and show it refused one step outside.
- **Done when:** The run log shows 200 on access reviews and 403 on users, the blueprint has no secret, and Sentinel shows the Medium alert for the 403.

## Must already exist

Chapters 13 (access reviews exist) and 16 (Sentinel on, `enable_sentinel`). The sponsor `grace.mwangi` is an enabled user. The owners `adm-ava.lin` and `adm-mei.tanaka` exist (chapter 9).

## Steps

1. [PC] PowerShell 7: `Connect-MgGraph` with the six scopes in the help of `lab/scripts/powershell/post-apply/New-AgentIdentity.ps1`. Run it with `-SkipFederatedCredential -SponsorUserPrincipalName grace.mwangi@<domain> -OwnerUserPrincipalNames adm-ava.lin@<domain>,adm-mei.tanaka@<domain> -AcceptPreview`. → `agent_identity.json` with four ids, `PermissionsGranted: none`. **LIVE**
2. [PC] Entra admin center > Entra ID > Agents > Agent identities > `contoso-access-review-assistant`. → Sponsor Grace Mwangi. No permissions. **LIVE**
3. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-25-agent-runtime`: in `lab.tfvars` set `enable_agent_runtime = true`, the four ids, the GitHub ids, `agent_grant_starts_on` = today, `agent_grant_expires_on` = today + 30 days (the module allows at most 90). Check that `enable_identity_additions_detections = true` (chapter 31 step 14 set it on Day 14); if 31 was dropped, set it in this PR. It deploys the alarm rules of chapters 25, 27, 28 and 29, each when its module is on. → The plan adds one `azuread_app_role_assignment`: `AccessReview.Read.All` on the agent identity, and one Sentinel rule, "Agent identity calls Graph outside its scope". **LIVE**
4. [PC] Graph Explorer, as `admin@`: POST the body from `terraform output -json agent_runtime_fic_request` to its `uri`, header `OData-Version: 4.0`. → 201. Blueprint > Certificates and secrets: 0 secrets, 0 certificates, 1 federated credential. **LIVE**
5. [PC] GitHub > Settings > Environments > New `agent-runtime`, required reviewer: you. Variables `AGENT_TENANT_ID`, `AGENT_BLUEPRINT_APP_ID`, `AGENT_APP_ID` from step 1. → The environment shows 3 variables and 0 secrets. **LIVE**
6. [PC] GitHub > Actions > agent-runtime > Run workflow, then Approve. In the lab one person starts the run and approves it; in production a second person approves (the environment's "Prevent self-review"). → The log: `In scope ... -> 200`, `Out of scope: GET /users -> 403 Authorization_RequestDenied`, `RESULT: as designed`. **LIVE**
7. [PC] Entra > Monitoring & health > Sign-in logs > Agent sign-ins (or Service principal sign-ins). → One sign-in by the agent identity, credential type federated. **LIVE**
8. Two hours later [PC] Sentinel > Incidents. → "Agent identity calls Graph outside its scope", Medium, path `/users`. **LIVE**
9. [PC] Entra > ID Governance > Lifecycle Workflows > Lifecycle Policies > Agent ID (Preview) > Default policy > Enable. → Enabled, scope All Agent IDs. **LIVE**
10. [PC] VS Code: `lab/terraform/modules/agent-runtime/tests/agent_runtime.tftest.hcl`, run `expired_grant_removes_the_permission`. → The plan on the end date removes the permission. **LIVE (offline)**

## Say this (in your own words)

- The agent has its own identity, a sponsor who answers for it, and two owners who can change it; its only credential is a trust in one GitHub environment, so no secret exists anywhere. (ADR 0018, ADR 0040)
- It holds one read, access reviews, for at most 90 days (this run: 30); on the end date the plan removes it, and it was refused with 403 one step outside. (ADR 0040, step 6)
- Conditional Access and access packages for agents need Microsoft Agent 365, a paid licence the trials do not include, so the end date is in code and the control is an alarm, not a block. (ADR 0040, Learn "What is Microsoft Entra Agent ID?", read 2026-12-05)

## If it goes wrong

- Step 4 refused (the blueprint does not take a GitHub issuer): this is the open `verify:` in ADR 0040. Record it in the ticket. Fallback: `-ManagedIdentityPrincipalId` (ADR 0018) needs an Azure host and money: do not do it in this window.
- Step 6 `AADSTS700213` or "no matching federated identity record": the subject must be `repo:OWNER@ID/REPO@ID:environment:agent-runtime`; compare with the run's OIDC claims.
- Step 6 exit 3: the token carries another role. Do not widen the allow-list; remove the extra grant.
- No incident after 2 hours: check `terraform output identity_additions_rules` lists `agent_graph_call_outside_scope` (step 3 turns the rules on). Graph activity logs can take up to 2 hours; check `MicrosoftGraphActivityLogs | where ServicePrincipalId == "<agent id>"`.

## Undo

PR: `enable_agent_runtime = false` (the permission goes). Graph Explorer: DELETE the federated credential. `New-AgentIdentity.ps1 -Remove`. Delete the `agent-runtime` environment.
