# 29. Access between applications

Apps and agents · [Contoso Health Identity Lab](../../README.md)

**An application calls a protected API with its own certificate-signed token. A wrong audience, a missing role and an expired token are refused.**

**Prepared, not run.** Built and tested with mocks for the second run. Nothing here ran in a tenant yet, so there is no clip and no evidence. The runbook says how it will run.

## Where it lives

| | |
|---|---|
| **Code** | The app-to-app module (arrives with the Terraform pull request on Day 0) · [The API and its caller](../../lab/apps/lab-results-api/README.md) · [The alarm](../../lab/kql/api-token-unexpected-client.kql) |
| **Test** | Module tests (mocked) (arrives with the Terraform pull request on Day 0) · [API tests](../../lab/apps/lab-results-api/tests) |
| **Decision** | [ADR 0044: access between applications](../../lab/docs/adr/0044-access-between-applications.md) |
| **Runbook** | [Walk-down 29](../../demo/walkdown/29-access-between-applications.md) |

---

[← 25. Identity for AI agents](25-identity-for-ai-agents.md) · [All chapters](../../README.md) · [30. OpenID Connect: Grafana and AWS →](30-openid-connect-grafana-and-aws.md)
