# 35. Tenant settings as tests

Platform as code · [Contoso Health Identity Lab](../../README.md)

**Six Maester tests and four checks of the lab's own rules read the tenant with no stored secret. One change made by hand in the portal fails both suites.**

**Prepared, not run.** Built and tested with mocks for the second run. Nothing here ran in a tenant yet, so there is no clip and no evidence. The runbook says how it will run.

## Where it lives

| | |
|---|---|
| **Code** | [The tenant tests](../../lab/tenant-tests/README.md) · [The workflow](../../.github/workflows/tenant-tests.yml) |
| **Test** | [Offline tests against fixtures](../../lab/tenant-tests/tests) |
| **Decision** | [ADR 0054: the tenant's settings as tests (Proposed)](../../lab/docs/adr/0054-tenant-settings-as-tests.md) |
| **Runbook** | [Walk-down 35](../../demo/walkdown/35-the-tenants-settings-as-tests.md) |

---

[← 34. Policy guardrails on](34-policy-guardrails-on.md) · [All chapters](../../README.md) · [22. Move an app from AD FS →](22-move-an-app-from-ad-fs.md)
