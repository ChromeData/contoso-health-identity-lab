#!/usr/bin/env python3
"""sync_drill.py - one incident drill on the lab's own automation, with the clock
(C07, ADR 0086).

The fault is the one field note 4 records for real: the Cloud Sync agent on
DC01 stops, HR changes keep reaching AD, and nothing reaches Entra. The drill
runs it twice and measures:

  TTD  time to detect   fault injected -> the first signal a person acts on
  TTR  time to recover  fault injected -> a fresh HR change is visible in Entra

  --mode alert      the signal is the Azure Monitor alert cloud-sync-stalled
                    (modules/identity-kpi-monitoring, enable_sync_stall_alert)
  --mode no-alert   the signal is the lab's readiness check (preflight.sh),
                    run the way a person runs it: every --human-interval
                    (default 2 h). In the first run the gap was six days.

In both modes the responder acts at once with the same fix, so the TTR
difference comes from detection alone (the method of the archived
observability lab, PAM-Cloud-Labs archive/lab-19, part A).

Every action is a shell command in a plan file (drill-plan.example.json), so
the drill logic here is tested offline with a fake clock, and the live
commands are reviewed as data. Nothing is sent anywhere by this file itself.

  sync_drill.py run   --plan plan.json --mode alert --out results-alert.json
  sync_drill.py probe --plan plan.json        # one HR test change (the heartbeat)

A step that never succeeds before its deadline is recorded as "not
detected" / "not recovered" with the time waited, never as 0.
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import shlex
import subprocess
import sys
import time
from dataclasses import dataclass
from typing import Callable

PLAN_KEYS = ("fault", "probe", "detect_alert", "detect_human", "fix", "recovered")


@dataclass
class Clock:
    now: Callable[[], float] = time.monotonic
    sleep: Callable[[float], None] = time.sleep
    wall: Callable[[], dt.datetime] = lambda: dt.datetime.now(dt.timezone.utc)


def shell(cmd: str) -> int:
    """Run one plan command; return its exit code. No shell=True: argv only."""
    return subprocess.run(shlex.split(cmd), check=False).returncode


def wait_for(check: Callable[[], bool], interval: float, deadline: float, clock: Clock) -> float | None:
    """Poll check() every interval seconds; seconds waited when true, None at the deadline."""
    start = clock.now()
    while True:
        if check():
            return clock.now() - start
        if clock.now() - start + interval > deadline:
            return None
        clock.sleep(interval)


def run_drill(plan: dict, mode: str, run: Callable[[str], int], clock: Clock, *,
              alert_poll: float = 60, human_interval: float = 7200,
              detect_deadline: float = 6 * 3600, recover_deadline: float = 3 * 3600) -> dict:
    missing = [k for k in PLAN_KEYS if k not in plan]
    if missing:
        raise ValueError(f"plan is missing {missing}")
    if mode not in ("alert", "no-alert"):
        raise ValueError("mode must be alert or no-alert")

    rec = {"mode": mode, "startedAtUtc": clock.wall().isoformat(), "steps": []}

    def step(name, rc, **kw):
        rec["steps"].append({"step": name, "rc": rc, "atUtc": clock.wall().isoformat(), **kw})

    t0 = clock.now()
    rc = run(plan["fault"])
    step("fault", rc)
    if rc != 0:
        rec["result"] = "fault not injected"
        return rec
    # The HR change that cannot reach Entra while the agent is stopped.
    step("probe", run(plan["probe"]))

    if mode == "alert":
        waited = wait_for(lambda: run(plan["detect_alert"]) == 0, alert_poll, detect_deadline, clock)
    else:
        # A person runs the readiness check every human_interval; the first
        # run is one interval after the fault (they just ran it before).
        clock.sleep(human_interval)
        waited = wait_for(lambda: run(plan["detect_human"]) != 0, human_interval, detect_deadline, clock)
        waited = None if waited is None else waited + human_interval
    ttd = None if waited is None else clock.now() - t0
    step("detect", 0 if ttd is not None else 1, waitedSeconds=waited)

    # Fix at once (also when not detected: the drill must end with sync back).
    step("fix", run(plan["fix"]))
    step("probe-after-fix", run(plan["probe"]))
    rec_wait = wait_for(lambda: run(plan["recovered"]) == 0, 60, recover_deadline, clock)
    ttr = None if rec_wait is None else clock.now() - t0
    step("recovered", 0 if ttr is not None else 1)

    rec["ttdSeconds"] = None if ttd is None else round(ttd, 1)
    rec["ttrSeconds"] = None if ttr is None else round(ttr, 1)
    rec["result"] = ("detected and recovered" if ttd is not None and ttr is not None
                     else "not detected before the deadline" if ttd is None
                     else "not recovered before the deadline")
    rec["finishedAtUtc"] = clock.wall().isoformat()
    return rec


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description="C07 sync-outage drill")
    sub = ap.add_subparsers(dest="cmd", required=True)
    r = sub.add_parser("run")
    r.add_argument("--plan", required=True)
    r.add_argument("--mode", required=True, choices=["alert", "no-alert"])
    r.add_argument("--out", required=True)
    r.add_argument("--human-interval", type=float, default=7200)
    p = sub.add_parser("probe")
    p.add_argument("--plan", required=True)
    a = ap.parse_args(argv)
    with open(a.plan, encoding="utf-8") as f:
        plan = json.load(f)
    if a.cmd == "probe":
        return shell(plan["probe"])
    rec = run_drill(plan, a.mode, shell, Clock(), human_interval=a.human_interval)
    with open(a.out, "w", encoding="utf-8") as f:
        json.dump(rec, f, indent=2)
    print(json.dumps({k: rec.get(k) for k in ("mode", "ttdSeconds", "ttrSeconds", "result")}))
    return 0 if rec.get("result") == "detected and recovered" else 1


if __name__ == "__main__":
    sys.exit(main())
