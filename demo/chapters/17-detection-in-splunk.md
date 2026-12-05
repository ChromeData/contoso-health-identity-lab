# 17. Detection in Splunk

Detect and respond · [Contoso Health Identity Lab](../../README.md)

**The same rules in the Splunk search language, tested on the same test events. One fired on live tenant rows.**

![Detection in Splunk](../loops/17-detection-in-splunk.webp)

[Full clip, 0:46](../videos/N07-the-second-camera.mp4)

## Where it lives

| | |
|---|---|
| **Code** | [The same rule in SPL](../../lab/splunk/detections/pim-activation.spl) · [The Splunk stack](../../lab/splunk/README.md) |
| **Test** | [The replay of test events](../../lab/splunk/replay-synthetic.py) |
| **Evidence** | [The live run](../../lab/evidence/splunk/20261105T164502Z-live) · [Capture log, rows E59, E61, E113](../../lab/evidence/capture-log.csv) |

---

[← 16. Detection in Sentinel](16-detection-in-sentinel.md) · [All chapters](../../README.md) · [18. Contain a compromised account →](18-contain-a-compromised-account.md)
