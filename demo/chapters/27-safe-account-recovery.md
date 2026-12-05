# 27. Safe account recovery

Sign-in security · [Contoso Health Identity Lab](../../README.md)

**A caller who lost every sign-in method gets a one-time pass only after a verified callback, from a recovery role that lasts 1 hour. Two attacks on the help desk get nothing.**

**Prepared, not run.** Built and tested with mocks for the second run. Nothing here ran in a tenant yet, so there is no clip and no evidence. The runbook says how it will run.

## Where it lives

| | |
|---|---|
| **Code** | The recovery role module (arrives with the Terraform pull request on Day 0) · [The ServiceNow check](../../lab/servicenow/helpdesk-recovery/README.md) · [The pass tool](../../lab/scripts/powershell/helpdesk/Invoke-RecoveryTap.ps1) · [The alarm](../../lab/kql/helpdesk-method-reset-outside-procedure.kql) |
| **Test** | Module tests (mocked) (arrives with the Terraform pull request on Day 0) · [ServiceNow check tests](../../lab/servicenow/helpdesk-recovery/tests) · [Pester](../../lab/scripts/powershell/tests/Invoke-RecoveryTap.Tests.ps1) |
| **Decision** | [ADR 0042: safe account recovery](../../lab/docs/adr/0042-safe-account-recovery-at-the-help-desk.md) |
| **Runbook** | [Walk-down 27](../../demo/walkdown/27-safe-account-recovery.md) |

---

[← 26. A passkey on a phone](26-a-passkey-on-a-phone.md) · [All chapters](../../README.md) · [32. Device health as a gate →](32-device-health-as-a-gate.md)
