# 26. A passkey on a phone

Sign-in security · [Contoso Health Identity Lab](../../README.md)

**Each admin registers a device-bound passkey in Microsoft Authenticator. Then one pull request moves CA002 from report-only to enforced. A gate in code refuses that line unless the pull request carries a fresh break-glass check and the measured share of admins with a passkey at 100 %. CA021 stays report-only.**

**Prepared, not run.** Built and tested with mocks for the second run. Nothing here ran in a tenant yet, so there is no clip and no evidence. The runbook says how it will run.

## Where it lives

| | |
|---|---|
| **Code** | The CA002 gate (arrives with the Terraform pull request on Day 0) |
| **Test** | Gate tests (no provider) (arrives with the Terraform pull request on Day 0) |
| **Decision** | [ADR 0041: an Authenticator passkey for admins](../../lab/docs/adr/0041-authenticator-passkey-finishes-phishing-resistant-admin-sign-in.md) |
| **Runbook** | [Walk-down 26](../../demo/walkdown/26-a-passkey-on-a-phone.md) |

---

[← 8. Break-glass accounts](08-break-glass-accounts.md) · [All chapters](../../README.md) · [27. Safe account recovery →](27-safe-account-recovery.md)
