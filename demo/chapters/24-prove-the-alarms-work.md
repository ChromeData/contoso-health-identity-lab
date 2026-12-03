# 24. Prove the alarms work

Detect and respond · [Contoso Health Identity Lab](../../README.md)

**Six Sentinel rules never fired. Five pass their tests and stay quiet on the real logs. The Kerberoasting rule failed on rows in the real log shape, and the fix is in the repo, not deployed.**

![Prove the alarms work](../loops/24-prove-the-alarms-work.webp)

[Full clip, 1:27](../videos/N24-prove-the-alarms-work.mp4)

## Where it lives

| | |
|---|---|
| **Code** | [The Kerberoasting rule (fixed)](../../lab/kql/kerberoast-rc4-service-ticket.kql) · [Its Splunk twin](../../lab/splunk/detections/kerberoast-rc4-service-ticket.spl) · [All the rules](../../lab/kql/README.md) |
| **Test** | [The KQL test harness](../../lab/monitoring/kusto-harness/README.md) · [The Kerberoasting cases](../../lab/monitoring/kusto-harness/cases/kerberoast-rc4-service-ticket.json) |
| **Evidence** | [The detection proof](../../lab/evidence/detection-proof/20261201T051529Z/README.md) · [The fix, tested](../../lab/evidence/detection-proof/20261201T051529Z/fix-in-repo/README.md) · [Field note 11: the lesson](../../lab/docs/field-notes.md) |

---

[← 18. Contain a compromised account](18-contain-a-compromised-account.md) · [All chapters](../../README.md) · [19. Change access with code →](19-change-access-with-code.md)
