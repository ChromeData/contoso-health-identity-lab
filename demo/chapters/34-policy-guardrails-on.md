# 34. Policy guardrails on

Platform as code · [Contoso Health Identity Lab](../../README.md)

**The two Azure Policy guardrails go on in Audit. One finding is fixed through a pull request. Then the Key Vault rule moves to Deny, and a request is refused.**

**Prepared, not run.** Built and tested with mocks for the second run. Nothing here ran in a tenant yet, so there is no clip and no evidence. The runbook says how it will run.

## Where it lives

| | |
|---|---|
| **Code** | [The guardrails](../../lab/terraform/modules/azure-guardrails/README.md) · Their alerts (arrives with the Terraform pull request on Day 0) |
| **Test** | The rollout, stage by stage (mocked) (arrives with the Terraform pull request on Day 0) · Alert tests (mocked) (arrives with the Terraform pull request on Day 0) |
| **Decision** | [ADR 0053: policy guardrails on (Proposed)](../../lab/docs/adr/0053-policy-guardrails-on.md) |
| **Runbook** | [Walk-down 34](../../demo/walkdown/34-policy-guardrails-on.md) |

---

[← 33. Cost guardrails as code](33-cost-guardrails-as-code.md) · [All chapters](../../README.md) · [35. Tenant settings as tests →](35-tenant-settings-as-tests.md)
