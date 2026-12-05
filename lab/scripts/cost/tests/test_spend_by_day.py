"""Offline tests for spend_by_day.py (stdlib only; no Azure, no AWS):
    python3 -I -m unittest discover -s lab/scripts/cost/tests -v

The mock that proves an alert fires: mocked Cost Management rows add up to
$9.86 on Day 4, and the report must say the 34 % alert ($9.86 of $29) is due;
at $9.85 it must say none.
"""
import io
import json
import os
import sys
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import spend_by_day as s  # noqa: E402

PLAN = os.path.join(os.path.dirname(HERE), "plan.json")


def azure_payload(daily):
    """A Cost Management query result in the documented shape: columns by
    name, UsageDate as yyyymmdd. The column ORDER is shuffled on purpose."""
    return {"properties": {
        "columns": [{"name": "UsageDate", "type": "Number"}, {"name": "Currency", "type": "String"},
                    {"name": "Cost", "type": "Number"}],
        "rows": [[int(d.replace("-", "")), "USD", c] for d, c in daily]}}


def aws_payload(daily):
    return {"ResultsByTime": [{"TimePeriod": {"Start": d}, "Total": {"UnblendedCost": {"Amount": str(c), "Unit": "USD"}}}
                              for d, c in daily]}


def run(azure, aws=None, start="2027-01-04", end="2027-01-08", extra=()):
    with tempfile.TemporaryDirectory() as t:
        af = os.path.join(t, "az.json")
        with open(af, "w") as fh:
            json.dump(azure, fh)
        argv = ["--azure-file", af, "--start", start, "--end", end, "--json", *extra]
        if aws is not None:
            wf = os.path.join(t, "aws.json")
            with open(wf, "w") as fh:
                json.dump(aws, fh)
            argv += ["--aws-file", wf]
        out, err = io.StringIO(), io.StringIO()
        with redirect_stdout(out), redirect_stderr(err):
            rc = s.main(argv)
        return rc, (json.loads(out.getvalue()) if out.getvalue().strip().startswith("{") else out.getvalue()), err.getvalue()


class AlertFires(unittest.TestCase):
    def test_34_percent_alert_is_due_at_9_86(self):
        rc, rep, _ = run(azure_payload([("2027-01-04", 0.25), ("2027-01-05", 0.30), ("2027-01-06", 4.00),
                                        ("2027-01-07", 3.00), ("2027-01-08", 2.31)]))
        self.assertEqual(rc, 0)
        self.assertEqual(rep["azure_cumulative"], 9.86)
        self.assertEqual(rep["alerts_due_percent"], [34])

    def test_no_alert_at_9_85(self):
        rc, rep, _ = run(azure_payload([("2027-01-04", 9.85)]))
        self.assertEqual(rep["alerts_due_percent"], [])

    def test_aws_cost_does_not_count_toward_the_azure_budget(self):
        rc, rep, _ = run(azure_payload([("2027-01-04", 8.00)]), aws_payload([("2027-01-04", 2.00)]))
        self.assertEqual(rep["alerts_due_percent"], [])
        self.assertEqual(rep["rows"][-1]["cumulative"], 10.0)


class Rules(unittest.TestCase):
    def test_on_the_plan_line_plus_4_no_money_rule(self):
        with open(PLAN) as fh:
            plan = json.load(fh)
        rc, rep, _ = run(azure_payload([("2027-01-04", round(s.plan_at(plan, 4) + 4.0, 2))]))
        self.assertFalse(any(v.startswith("MONEY RULE") for v in rep["verdicts"]))

    def test_money_rule_breaks_before_day_11(self):
        rc, rep, _ = run(azure_payload([("2027-01-04", 12.0), ("2027-01-08", 8.5)]))
        self.assertEqual(rc, 1)
        self.assertTrue(any(v.startswith("MONEY RULE") for v in rep["verdicts"]))

    def test_guard_broken_over_30(self):
        rc, rep, _ = run(azure_payload([("2027-01-04", 31.0)]), start="2027-01-04", end="2027-01-20")
        self.assertEqual(rc, 1)
        self.assertTrue(any(v.startswith("GUARD BROKEN") for v in rep["verdicts"]))

    def test_plan_line_is_interpolated(self):
        with open(PLAN) as fh:
            plan = json.load(fh)
        self.assertEqual(s.plan_at(plan, 0), 0.0)
        self.assertAlmostEqual(s.plan_at(plan, 27), 29.55)
        self.assertTrue(plan["cumulative_plan"][-1]["usd"] <= plan["guard_usd"])

    def test_markdown_states_the_limits(self):
        with tempfile.TemporaryDirectory() as t:
            af = os.path.join(t, "az.json")
            with open(af, "w") as fh:
                json.dump(azure_payload([("2027-01-04", 1.0)]), fh)
            out = io.StringIO()
            with redirect_stdout(out):
                s.main(["--azure-file", af, "--start", "2027-01-04", "--end", "2027-01-04"])
        self.assertIn("8 to 24 hours late", out.getvalue())
        self.assertIn("alarm, not a stop", out.getvalue())


class WrongInput(unittest.TestCase):
    def test_columns_missing_is_refused(self):
        rc, _, err = run({"properties": {"columns": [{"name": "Cost"}], "rows": [[1.0]]}})
        self.assertEqual(rc, 2)
        self.assertIn("UsageDate", err)

    def test_aws_in_another_currency_is_refused(self):
        bad = {"ResultsByTime": [{"TimePeriod": {"Start": "2027-01-04"},
                                  "Total": {"UnblendedCost": {"Amount": "1", "Unit": "EUR"}}}]}
        rc, _, err = run(azure_payload([]), bad)
        self.assertEqual(rc, 2)
        self.assertIn("EUR", err)

    def test_end_before_start_is_refused(self):
        rc, _, _ = run(azure_payload([]), start="2027-01-08", end="2027-01-04")
        self.assertEqual(rc, 2)


if __name__ == "__main__":
    unittest.main()
