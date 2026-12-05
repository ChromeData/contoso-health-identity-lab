"""Offline tests for the C07 drill logic (ADR 0086), with a fake clock and fake
commands. Run: python3 -I -m unittest discover -s lab/monitoring/drills/tests -v

What they pin:
  * TTD and TTR are measured from the fault, in both modes;
  * with the alert, TTD is the alert's delay (minutes); without it, the next
    readiness check a person runs (hours);
  * a signal that never comes is "not detected", never 0;
  * the fix runs even when nothing detected the fault (the drill ends healthy);
  * a fault that was not injected ends the drill at once.
"""
import os
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import sync_drill as d  # noqa: E402
import datetime as dt  # noqa: E402

PLAN = {k: k for k in d.PLAN_KEYS}


class FakeWorld:
    """The lab, simulated: the agent stops at fault, the alert fires `alert_after`
    seconds later, the readiness check fails while sync is down, sync recovers
    `recover_after` seconds after the fix."""

    def __init__(self, alert_after=1500, recover_after=300, fault_ok=True, alert_never=False):
        self.t = 0.0
        self.fault_at = None
        self.fix_at = None
        self.alert_after, self.recover_after = alert_after, recover_after
        self.fault_ok, self.alert_never = fault_ok, alert_never
        self.calls = []

    def clock(self):
        return d.Clock(now=lambda: self.t, sleep=self._sleep,
                       wall=lambda: dt.datetime(2026, 12, 5, tzinfo=dt.timezone.utc) + dt.timedelta(seconds=self.t))

    def _sleep(self, s):
        self.t += s

    def run(self, cmd):
        self.calls.append(cmd)
        if cmd == "fault":
            if not self.fault_ok:
                return 1
            self.fault_at = self.t
            return 0
        if cmd == "detect_alert":
            return 0 if (not self.alert_never and self.t - self.fault_at >= self.alert_after) else 1
        if cmd == "detect_human":  # preflight --check: non-zero while sync is down
            return 1 if self.fix_at is None else 0
        if cmd == "fix":
            self.fix_at = self.t
            return 0
        if cmd == "recovered":
            return 0 if self.fix_at is not None and self.t - self.fix_at >= self.recover_after else 1
        return 0


class Drill(unittest.TestCase):
    def test_alert_mode_measures_minutes(self):
        w = FakeWorld(alert_after=1500, recover_after=300)
        r = d.run_drill(PLAN, "alert", w.run, w.clock(), alert_poll=60)
        self.assertEqual(r["result"], "detected and recovered")
        self.assertAlmostEqual(r["ttdSeconds"], 1500, delta=60)
        self.assertAlmostEqual(r["ttrSeconds"], 1800, delta=120)

    def test_no_alert_mode_waits_for_the_human_check(self):
        w = FakeWorld()
        r = d.run_drill(PLAN, "no-alert", w.run, w.clock(), human_interval=7200)
        self.assertEqual(r["ttdSeconds"], 7200)
        self.assertGreater(r["ttrSeconds"], r["ttdSeconds"])

    def test_alert_that_never_fires_is_not_zero(self):
        w = FakeWorld(alert_never=True)
        r = d.run_drill(PLAN, "alert", w.run, w.clock(), alert_poll=60, detect_deadline=3600)
        self.assertIsNone(r["ttdSeconds"])
        self.assertEqual(r["result"], "not detected before the deadline")
        self.assertIn("fix", w.calls, "the drill must still fix the fault")

    def test_fault_not_injected_stops_the_drill(self):
        w = FakeWorld(fault_ok=False)
        r = d.run_drill(PLAN, "alert", w.run, w.clock())
        self.assertEqual(r["result"], "fault not injected")
        self.assertNotIn("fix", w.calls)

    def test_plan_must_name_every_step(self):
        with self.assertRaises(ValueError):
            d.run_drill({"fault": "x"}, "alert", lambda c: 0, d.Clock())

    def test_example_plan_names_every_step(self):
        import json
        with open(os.path.join(os.path.dirname(__file__), "..", "drill-plan.example.json"), encoding="utf-8") as f:
            plan = json.load(f)
        self.assertTrue(all(k in plan for k in d.PLAN_KEYS))


if __name__ == "__main__":
    unittest.main()
