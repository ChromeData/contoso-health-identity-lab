# 6. The employee leaves

Identity lifecycle · [Contoso Health Identity Lab](../../README.md)

**HR ends Sam's job. Active Directory, Entra, ServiceNow, and AWS each disable the account, with no ticket.**

![The employee leaves](../loops/06-the-employee-leaves.webp)

[Full clip, 1:03](../videos/N08-leaving.mp4)

## Where it lives

| | |
|---|---|
| **Code** | [The leaver script](../../lab/scripts/powershell/04-Leaver.ps1) · [The leaver Logic App (Terraform)](../../lab/terraform/modules/leaver-extension/README.md) |
| **Test** | [Leaver tests](../../lab/scripts/powershell/tests/04-Leaver.Tests.ps1) · [Logic App tests](../../lab/terraform/modules/leaver-extension/tests) |
| **Evidence** | [Capture log, rows E176, E187](../../lab/evidence/capture-log.csv) |
| **Decision** | [ADR 0029: the leaver removes automatic packages through a Logic App](../../lab/docs/adr/0029-leaver-removes-birthright-packages-through-a-logic-app.md) · [ADR 0037: the leaver Logic App's Graph permission](../../lab/docs/adr/0037-leaver-logic-app-needs-an-app-only-graph-permission.md) |
| **Runbook** | [What the leaver does, in order, and what it does not do](../../lab/hris/README.md) |

---

[← 5. The employee changes jobs](05-the-employee-changes-jobs.md) · [All chapters](../../README.md) · [7. Conditional Access and MFA →](07-conditional-access-and-mfa.md)
