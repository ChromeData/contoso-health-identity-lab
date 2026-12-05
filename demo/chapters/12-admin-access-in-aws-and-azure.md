# 12. Admin access in AWS and Azure

Privileged access · [Contoso Health Identity Lab](../../README.md)

**People reach an AWS server shell only through Session Manager, during a temporary admin window. My automation role still had standing admin and opened a shell with no activation. In Azure an admin borrows a narrow VM role.**

![Admin access in AWS and Azure](../loops/12-admin-access-in-aws-and-azure.webp)

[Full clip, 1:06](../videos/N15-aws-server-access-and-azure-least-privilege.mp4)

## Where it lives

| | |
|---|---|
| **Code** | [The AWS side (Terraform)](../../lab/terraform/aws/README.md) · [Session Manager](../../lab/terraform/aws/session-manager.tf) · [Least privilege in Azure](../../lab/terraform/envs/bootstrap/least-privilege.tf) |
| **Test** | [AWS tests](../../lab/terraform/aws/tests) · [Bootstrap tests](../../lab/terraform/envs/bootstrap/tests) |
| **Evidence** | [The Session Manager run](../../lab/evidence/aws-session-manager/20261107T0113Z) · [The Azure role run](../../lab/evidence/azure-least-privilege/20261107T0230Z) · [Capture log, rows E126, E127](../../lab/evidence/capture-log.csv) |
| **Decision** | [ADR 0025: AWS admin through Entra, just in time](../../lab/docs/adr/0025-aws-admin-just-in-time-through-entra.md) |

---

[← 11. Harden Active Directory](11-harden-active-directory.md) · [All chapters](../../README.md) · [31. A real PAM vault →](31-a-real-pam-vault.md)
