# 30. OpenID Connect: Grafana and AWS

Apps and agents · [Contoso Health Identity Lab](../../README.md)

**A person signs in to Grafana with Entra, and the role comes from the token. The pipeline reaches AWS with no key, and only from the main branch.**

**Prepared, not run.** Built and tested with mocks for the second run. Nothing here ran in a tenant yet, so there is no clip and no evidence. The runbook says how it will run.

## Where it lives

| | |
|---|---|
| **Code** | The Grafana app module (arrives with the Terraform pull request on Day 0) · [Grafana](../../lab/oidc/grafana/README.md) · [The AWS proof](../../lab/oidc/aws/README.md) |
| **Test** | Module tests (mocked) (arrives with the Terraform pull request on Day 0) · [The AWS proof test](../../lab/oidc/aws/tests) · The main-branch-only trust test (arrives with the Terraform pull request on Day 0) |
| **Decision** | [ADR 0045: OpenID Connect twice](../../lab/docs/adr/0045-openid-connect-grafana-and-aws.md) |
| **Runbook** | [Walk-down 30](../../demo/walkdown/30-openid-connect-grafana-and-aws.md) |

---

[← 29. Access between applications](29-access-between-applications.md) · [All chapters](../../README.md)
