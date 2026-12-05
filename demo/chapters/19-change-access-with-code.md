# 19. Change access with code

Platform as code · [Contoso Health Identity Lab](../../README.md)

**A Terraform change moves AWS access from nurses to cloud engineers, from commit to pull request to plan.**

- In the walk-down this runs on Day 3, before Sam's hire in chapter 1, so his job title has a package on day one.
- The same change was made twice for the first recordings (PR #200 and #204) and undone each time (#202 and #206). The rebuild makes it once, for real.
- I am the only human reviewer. The bot opens and merges the pull request; I approve it and the apply. When I write the change myself, my approval is a self-review. In production a second engineer approves ([how this is checked](../../lab/docs/assurance.md)).
- Evidence: E01 is the first plan comment from the read-only PLAN identity (PR #6). E02, the first apply, ran before the reviewer gate existed (the repo was private then).

![Change access with code](../loops/19-change-access-with-code.webp)

[Full clip, 2:06](../videos/N01-the-blueprints.mp4)

## Where it lives

| | |
|---|---|
| **Code** | [The packages](../../lab/terraform/modules/entitlement/variables.tf) · [The catalog](../../lab/iga/access-catalog.json) · [Who gets each package](../../lab/iga/birthright-rules.json) · [The plan workflow](../../.github/workflows/terraform-plan.yml) · [The apply workflow](../../.github/workflows/terraform-apply.yml) |
| **Test** | [Pipeline script tests](../../.github/scripts/tests) · [Entitlement tests](../../lab/terraform/modules/entitlement/tests/governance.tftest.hcl) |
| **Evidence** | [Capture log, row E01 (the first plan comment)](../../lab/evidence/capture-log.csv) |
| **Decision** | [ADR 0004: the pipeline signs in with no secret](../../lab/docs/adr/0004-pipeline-workload-identity-federation.md) · [ADR 0005: the risk of the apply identity](../../lab/docs/adr/0005-risk-acceptance-apply-identity-tier0.md) |

---

[← 24. Prove the alarms work](24-prove-the-alarms-work.md) · [All chapters](../../README.md) · [20. Checks on the code →](20-checks-on-the-code.md)
