# 20. Checks on the code

Platform as code · [Contoso Health Identity Lab](../../README.md)

**A Kubernetes permission check, and scanners seen to fail on an unsafe file on every pull request.**

- The self-test runs on every pull request, but it is not one of the five required checks (`lab/pipelines/ruleset/main-protection.json`), so a red self-test does not block a merge.
- For TruffleHog the self-test proves the detector, not the gate. The gate fails only on a secret that TruffleHog verifies as live, and no test file can hold a live secret (ADR 0026).

![Checks on the code](../loops/20-checks-on-the-code.webp)

[Full clip, 0:41](../videos/N16-code-checks.mp4)

## Where it lives

| | |
|---|---|
| **Code** | [The scanner self-test](../../lab/pipelines/scanner-selftest/selftest.sh) · [The test workflow](../../.github/workflows/lab-tests.yml) · [The nightly drift check](../../.github/workflows/config-drift.yml) |
| **Test** | [Self-test tests](../../lab/pipelines/scanner-selftest/tests) |
| **Evidence** | [The Kubernetes role check run](../../lab/evidence/k8s-rbac-lint/20261106T071006Z) |
| **Decision** | [ADR 0026: each check is seen to fail](../../lab/docs/adr/0026-positive-controls-every-check-seen-to-fail.md) · [ADR 0021: drift detection](../../lab/docs/adr/0021-configuration-drift-detection.md) |

---

[← 19. Change access with code](19-change-access-with-code.md) · [All chapters](../../README.md) · [21. The lab in VS Code and GitHub →](21-the-lab-in-vs-code-and-github.md)
