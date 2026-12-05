"""Offline tests for send_kpi_snapshot.py (C06). Run:
python3 -I -m unittest discover -s lab/scripts/kpi/tests -v
They read a real snapshot the lab measured (lab/evidence/kpis/20261105T151958Z.json).
"""
import json
import os
import sys
import tempfile
import unittest

HERE = os.path.dirname(__file__)
sys.path.insert(0, os.path.join(HERE, ".."))
import send_kpi_snapshot as s  # noqa: E402

SNAP = os.path.join(HERE, "..", "..", "..", "evidence", "kpis", "20261105T151958Z.json")


class Rows(unittest.TestCase):
    def setUp(self):
        self.rows = {r["KpiName"]: r for r in s.rows_from_snapshot(SNAP)}

    def test_one_row_per_kpi(self):
        with open(SNAP, encoding="utf-8") as f:
            self.assertEqual(len(self.rows), len(json.load(f)["kpis"]))

    def test_measured_value_is_sent(self):
        r = self.rows["admin_standing_users"]
        self.assertEqual((r["Status"], r["Value"], r["Unit"]), ("measured", 1.0, "users"))

    def test_not_measured_is_never_zero(self):
        r = self.rows["access_review_completion_pct"]
        self.assertEqual(r["Status"], "not-measured")
        self.assertNotIn("Value", r)

    def test_columns_match_the_table(self):
        allowed = {"TimeGenerated", "KpiName", "Status", "Value", "Unit", "Label", "SnapshotSha256"}
        for r in self.rows.values():
            self.assertLessEqual(set(r), allowed)

    def test_foreign_file_is_refused(self):
        with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False) as f:
            json.dump({"kpis": {}}, f)
        try:
            with self.assertRaises(ValueError):
                s.rows_from_snapshot(f.name)
        finally:
            os.unlink(f.name)


if __name__ == "__main__":
    unittest.main()
