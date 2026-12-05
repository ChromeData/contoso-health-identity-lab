# ADR 0086: Measure time to detect and time to recover for a sync outage, with and without the alarm

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** BUILT (2026-12-05): `cloud-sync-stalled.kql` has 6 harness cases that pass `harness.py check` offline; `sync_drill.py` passes 6 tests with a fake clock; the alert is a flag in `modules/identity-kpi-monitoring` (mocked runs pass). The drill has not run against the lab.
- **Date:** 2026-12-05
- **Scope:** Contoso Health lab scenario. Backlog chapter C07.
- **Reuses:** the method of the archived observability lab (PAM-Cloud-Labs, `archive/lab-19-observability-and-posture`, part A, 2026-12-03): one fault, two runs (no alerting, alerting), the same fix at once in both, TTD and TTR from timestamps.

## Context

Field note 4: from 2026-10-29 to 2026-11-05 directory sync was paused. HR changes reached AD; none reached Entra. Nobody knew for six days, until a readiness check before a recording. `hr-leaver-lag.kql` alarms for a late leaver only; a hire or a mover waiting for sync raises nothing.

## Options considered

1. **A log alert on the pipe itself:** HR wrote to AD 20+ minutes ago and Cloud Sync wrote nothing to Entra since.
2. **Poll the sync job's status in Graph** (quarantine state) from a scheduled job. Direct, but it needs a new scheduled identity with Synchronization.Read.All, and it misses an agent that is up but not exporting.
3. **Entra provisioning email notifications** for quarantine. Built in, but email only, and only for quarantine.

## Decision

Option 1 (`lab/kql/cloud-sync-stalled.kql`, High), plus the quarantine email (option 3) as free defence in depth. Its blind spot is a quiet period with no HR change; the drill's probe (`probe.sh`, one HR change for the drill account 499999) can run hourly to close it.

**The drill (`lab/monitoring/drills/sync_drill.py`):**

| Phase | Action |
|---|---|
| Fault | Stop `AADConnectProvisioningAgent` on DC01 (`az vm run-command`) |
| Probe | One HR change for 499999 through API-driven inbound provisioning |
| Detect, alert mode | The Azure Monitor alert `alert-contoso-cloud-sync-stalled` fires |
| Detect, no-alert mode | `preflight.sh --check` fails, run the way a person runs it: every 2 hours |
| Fix | Start the service, clear the quarantine (`preflight.sh` fix mode) |
| Recovered | The probe's new job title is on the Entra user |

A step that never succeeds is "not detected" / "not recovered" with the time waited, never 0.

## Consequences

**Positive**
- A number for the service owner and the on-call review: "detection went from N hours to M minutes", measured on the lab's own automation, not a toy service.

**Negative, said plainly**
- **The no-alert number is set by how often a person checks.** The drill uses 2 hours; the real history was 6 days. Say both.
- The alert's TTD has a floor: 20 minutes of grace plus up to 15 minutes until the next run, plus Log Analytics ingestion delay (minutes).
- `preflight.sh --check` fails for other reasons too (trial dates, Splunk). The drill starts only when it says READY.
- DC01 must run for the drill: it bills (about $0.17 an hour, RUN-PLAN). Run it on a DC day.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| TTD and TTR, no-alert mode | `sync_drill.py run --mode no-alert` results JSON | record. fill after running |
| TTD and TTR, alert mode | `sync_drill.py run --mode alert` | TTD under 40 minutes. fill after running |
| TTR change | the two records | fill after running |

## Revisit trigger

- Domain controllers stop shutting down at night (production): the stall becomes rare, keep the alert.
- Cloud Sync status reaches Log Analytics directly: alert on it instead.

## Evidence

- `lab/kql/cloud-sync-stalled.kql`, `lab/monitoring/kusto-harness/cases/cloud-sync-stalled.json`
- `lab/monitoring/drills/` (`sync_drill.py`, `drill-plan.example.json`, `probe.sh`, `probe-in-entra.sh`, `alert-fired.sh`, `fix-sync.sh`, `tests/`)
- `lab/docs/field-notes.md` section 4; runbook `demo/walkdown/backlog/C07-measured-recovery.md`

## Sources (read 2026-12-05)

- `lab/docs/field-notes.md`, note 4 (the six-day stall and its cause).
- PAM-Cloud-Labs `archive/lab-19-observability-and-posture/findings/part-a-drills.txt` (method and its own measured results; not this lab's numbers).
- verify: the Windows service name of the Entra provisioning agent on DC01 (`Get-Service *Provisioning*`) and the quarantine notification email setting on the Cloud Sync configuration page, on the day.
