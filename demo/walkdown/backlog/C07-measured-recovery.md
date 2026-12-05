# C07. Measured recovery: the sync agent stops, with and without the alarm

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Backlog · 5 h on a DC day (mostly waiting) · about $1.20 (DC01 hours) · needs P1 (E5 trial) · **after C06** (same module, C06's action group)

## Ticket (open it first)

- **Summary:** C07: drill the six-day sync stall of field note 4; measure time to detect and time to recover with and without the new alarm
- **Priority:** Medium
- **Request:** Stop the Cloud Sync agent on DC01, send an HR change, and measure TTD and TTR twice: once with no alarm (a person checks every 2 hours), once with the `cloud-sync-stalled` alarm.
- **Done when:** Two drill records with TTD and TTR, and the change written in ADR 0086.

## Must already exist

A DC day (DC01 running, RUN-PLAN Days 2 to 11). Chapters 1 and 2 (HR feed and Cloud Sync work). C06's action group. `preflight.sh --check` says READY. The drill account 499999 created once with `bash lab/monitoring/drills/probe.sh` (HR_SP and HR_JOB as in `preflight.sh`).

## Steps

1. [PC, WSL] `cp lab/monitoring/drills/drill-plan.example.json drill-plan.json`; fill the alert rule id (after step 5). Read every command aloud: three change things, three only read. **LIVE**
2. [PC, WSL] `bash lab/scripts/demo/preflight.sh --check` → READY. **LIVE**
3. [PC, WSL] Run 1, no alarm: `python3 lab/monitoring/drills/sync_drill.py run --plan drill-plan.json --mode no-alert --out drill-no-alert.json` (as the operator). It stops the agent, sends the change, and runs the readiness check every 2 hours. → After about 2 hours: NOT READY; it fixes and waits for the change in Entra. **LIVE** (record the start and the end)
4. [PC] While it waits: Entra admin center > Identity > Hybrid management > Microsoft Entra Connect > Cloud sync > the configuration. → Agent status unhealthy, job quarantined after a while. **LIVE**
5. [PC] PR `enable_sync_stall_alert = true` (C06's action group). Apply. **LIVE**
6. [PC, WSL] `export DRILL_STARTED_UTC=$(date -u +%FT%TZ)`; run 2: the step 3 command with `--mode alert --out drill-alert.json`. → An email "directory sync stalled" in 20 to 40 minutes; the drill fixes at once. **LIVE**
7. [PC, WSL] `jq '{mode, ttdSeconds, ttrSeconds, result}' drill-*.json`. Write both into ADR 0086 "How it is measured" in a PR, with the record files in `lab/evidence/drills/<date>/`. **LIVE**

## Say this (in your own words)

- In the first run nobody saw this for six days; a person checking twice a shift sees it in 2 hours; the alarm saw it in <measured> minutes. (field note 4, ADR 0086)
- Both runs used the same fix at once, so the difference comes from detection alone. (ADR 0086, method of the archived observability lab)
- The alarm watches the whole pipe: HR reached AD, nothing reached Entra. (`lab/kql/cloud-sync-stalled.kql`)

## How long, what it costs

About 5 hours, most of it waiting (run 1 is at least 2 hours by design). DC01 `Standard_D2als_v7` Windows: $0.172 an hour (RUN-PLAN), 5 hours about $0.86, plus the NAT gateway on a DC day (about $0.045 an hour). The alert: $0.50 a month while it exists.

## If it goes wrong

- The fault step fails: the service name differs. On DC01, `Get-Service *Provisioning*`, fix the plan.
- The alert never fires: check that the HR change reached AD (inbound provisioning log, success). No HR change, no signal: that is the rule's blind spot.
- Recovery waits forever: the job is still quarantined. Entra > Cloud sync > the configuration > Restart sync, or `preflight.sh` again.

## Undo and stop all billing

The drill always ends with the fix. Check `preflight.sh --check` → READY. Keep `enable_sync_stall_alert` on (it is the control), or PR it to `false`. DC01 shuts down at 7 pm by itself.
