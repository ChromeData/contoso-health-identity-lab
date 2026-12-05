# 28. Guest and partner access

Governance and audit · [Contoso Health Identity Lab](../../README.md)

**One partner tenant may request an access package; every other organisation is blocked. Guests need MFA, the access ends after 90 days, and a review removes anyone nobody confirms.**

**Prepared, not run.** Built and tested with mocks for the second run. Nothing here ran in a tenant yet, so there is no clip and no evidence. The runbook says how it will run.

## Where it lives

| | |
|---|---|
| **Code** | The guest module (CA080) (arrives with the Terraform pull request on Day 0) · [The alarm](../../lab/kql/guest-invited-outside-access-package.kql) |
| **Test** | Module tests (mocked) (arrives with the Terraform pull request on Day 0) |
| **Decision** | [ADR 0043: guest and partner access](../../lab/docs/adr/0043-guest-and-partner-access.md) |
| **Runbook** | [Walk-down 28](../../demo/walkdown/28-guest-and-partner-access.md) |

---

[← 15. Audit evidence](15-audit-evidence.md) · [All chapters](../../README.md) · [16. Detection in Sentinel →](16-detection-in-sentinel.md)
