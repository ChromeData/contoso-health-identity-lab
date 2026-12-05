# 25. Identity for AI agents

Apps and agents · [Contoso Health Identity Lab](../../README.md)

**An AI agent gets its own identity: one Graph read that ends in at most 90 days (this run sets 30), a token from a GitHub job with no secret, and an alarm on any call outside that scope.**

**Prepared, not run.** Built and tested with mocks for the second run. Nothing here ran in a tenant yet, so there is no clip and no evidence. The runbook says how it will run.

## Where it lives

| | |
|---|---|
| **Code** | The agent runtime module (arrives with the Terraform pull request on Day 0) · [The agent](../../lab/agents/access-review-assistant/agent.mjs) · [Its workflow](../../.github/workflows/agent-runtime.yml) · [The alarm](../../lab/kql/agent-graph-call-outside-scope.kql) |
| **Test** | Module tests (mocked) (arrives with the Terraform pull request on Day 0) · [Agent tests](../../lab/agents/access-review-assistant/tests) |
| **Decision** | [ADR 0040: the agent's first permission, runtime and end date](../../lab/docs/adr/0040-agent-identity-runtime-and-first-permission.md) |
| **Runbook** | [Walk-down 25](../../demo/walkdown/25-identity-for-ai-agents.md) |

---

[← 23. Move the clinic from Okta](23-move-the-clinic-from-okta.md) · [All chapters](../../README.md) · [29. Access between applications →](29-access-between-applications.md)
