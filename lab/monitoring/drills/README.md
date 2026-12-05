# lab/monitoring/drills: the sync-outage drill, with the clock

Stops the Cloud Sync agent on DC01, sends one HR change, and measures time to detect and time to recover, once with no alarm (a person runs the readiness check every 2 hours) and once with `cloud-sync-stalled` (C06/C07 module flag). Decision: [ADR 0086](../../docs/adr/0086-measured-recovery-sync-outage-drill.md). Runbook: [C07](../../../demo/walkdown/backlog/C07-measured-recovery.md).

```bash
cp drill-plan.example.json drill-plan.json     # fill the alert rule id
python3 sync_drill.py run --plan drill-plan.json --mode no-alert --out drill-no-alert.json
python3 sync_drill.py run --plan drill-plan.json --mode alert --out drill-alert.json
```

Method from the archived observability lab (PAM-Cloud-Labs, `archive/lab-19-observability-and-posture`, part A): the same fix at once in both runs, so the difference comes from detection alone. A signal that never comes is "not detected", never 0.

Tests: `python3 -I -m unittest discover -s lab/monitoring/drills/tests -v` (fake clock). **Status:** BUILT. The drill has not run against the lab.
