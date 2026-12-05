# 21. The lab in VS Code and GitHub

Platform as code · [Contoso Health Identity Lab](../../README.md)

**The code in VS Code, the GitHub Actions runs, the pull requests, and the approval before each apply.**

- The rule: the bot opens and merges each pull request, I approve it as the code owner, and I approve each apply of the exact plan. I am the only human ([how this is checked](../../lab/docs/assurance.md)).

![The lab in VS Code and GitHub](../loops/21-the-lab-in-vs-code-and-github.webp)

[Full clip, 0:55](../videos/N17-close-vscode-github.mp4)

## Where it lives

| | |
|---|---|
| **Code** | [The Terraform](../../lab/terraform/README.md) · [Small examples](../../lab/terraform/examples/README.md) · [The workflows](../../.github/workflows) · [How the pipeline works](../../lab/pipelines/README.md) |
| **Test** | [The Terraform tests](../../lab/terraform/docs/tests.md) |
| **Evidence** | [How the evidence folder works](../../lab/evidence/README.md) |
| **Decision** | [ADR 0004: the pipeline signs in with no secret](../../lab/docs/adr/0004-pipeline-workload-identity-federation.md) |

---

[← 20. Checks on the code](20-checks-on-the-code.md) · [All chapters](../../README.md) · [33. Cost guardrails as code →](33-cost-guardrails-as-code.md)
