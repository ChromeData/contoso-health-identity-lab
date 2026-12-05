# 31. A real PAM vault

Privileged access · [Contoso Health Identity Lab](../../README.md)

**Delinea Secret Server holds the Tier-0 AD passwords. People sign in to it through Entra, rotate the passwords, and check one out with approval. Its audit goes to Sentinel.**

**Prepared, not run.** Built and tested with mocks for the second run. Nothing here ran in a tenant yet, so there is no clip and no evidence. The runbook says how it will run.

## Where it lives

| | |
|---|---|
| **Code** | The vault sign-in module (arrives with the Terraform pull request on Day 0) · [The audit feed](../../lab/pam/secret-server/README.md) · [The alarm](../../lab/kql/pam-vault-emergency-access.kql) |
| **Test** | Module tests (mocked) (arrives with the Terraform pull request on Day 0) · [Audit feed tests](../../lab/pam/secret-server/tests) |
| **Decision** | [ADR 0050: Delinea Secret Server beside Key Vault and Bastion (Proposed)](../../lab/docs/adr/0050-delinea-secret-server-beside-key-vault-and-bastion.md) |
| **Runbook** | [Walk-down 31](../../demo/walkdown/31-a-real-pam-vault.md) |

---

[← 12. Admin access in AWS and Azure](12-admin-access-in-aws-and-azure.md) · [All chapters](../../README.md) · [13. Access governance →](13-access-governance.md)
