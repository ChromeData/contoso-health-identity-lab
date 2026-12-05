# 32. Device health as a gate

Sign-in security · [Contoso Health Identity Lab](../../README.md)

**A Windows 11 device built at no cost becomes compliant in Intune. A compliant device gets in; an unmanaged and a non-compliant device are refused. CA031 on the admin roles stays report-only.**

**Prepared, not run.** Built and tested with mocks for the second run. Nothing here ran in a tenant yet, so there is no clip and no evidence. The runbook says how it will run.

## Where it lives

| | |
|---|---|
| **Code** | CA031 (arrives with the Terraform pull request on Day 0) · The compliance policy (arrives with the Terraform pull request on Day 0) · [The alarm](../../lab/kql/admin-signin-noncompliant-device.kql) |
| **Test** | Module tests (mocked) (arrives with the Terraform pull request on Day 0) · Intune root tests (mocked) (arrives with the Terraform pull request on Day 0) |
| **Decision** | [ADR 0051: device health as a gate (Proposed)](../../lab/docs/adr/0051-device-health-as-a-gate.md) |
| **Runbook** | [Walk-down 32](../../demo/walkdown/32-device-health-as-a-gate.md) |

---

[← 27. Safe account recovery](27-safe-account-recovery.md) · [All chapters](../../README.md) · [9. Temporary admin rights →](09-temporary-admin-rights.md)
