"""Offline tests for ss_audit_feed.py (stdlib only, no vault, no Azure):
    python3 -I -m unittest discover -s lab/pam/secret-server/tests -v
"""
import io
import json
import os
import sys
import tempfile
import unittest
import urllib.error
from contextlib import redirect_stderr, redirect_stdout

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import ss_audit_feed as feed  # noqa: E402

SAMPLE = os.path.join(HERE, "fixtures", "audit-sample.json")
NOW = "2026-12-10T17:00:00Z"


def build(argv):
    out, err = io.StringIO(), io.StringIO()
    with redirect_stdout(out), redirect_stderr(err):
        rc = feed.main(argv)
    return rc, out.getvalue(), err.getvalue()


class BuildRows(unittest.TestCase):
    def setUp(self):
        rc, out, self.err = build(["build", "--input", SAMPLE, "--now", NOW])
        self.assertEqual(rc, 0, self.err)
        self.rows = json.loads(out)

    def ops(self):
        return [r["Operation"] for r in self.rows]

    def test_checkout_and_checkin_reach_the_table_for_the_ad_account(self):
        out = [r for r in self.rows if r["Operation"] == "check-out"]
        inn = [r for r in self.rows if r["Operation"] == "check-in"]
        self.assertEqual(len(out), 1)
        self.assertEqual(len(inn), 1)
        self.assertEqual(out[0]["Account"], "tier0-admin-01")
        self.assertTrue(out[0]["AccountResolved"])
        self.assertEqual(out[0]["TimeGenerated"], "2026-12-10T14:00:00Z")
        self.assertEqual(inn[0]["TimeGenerated"], "2026-12-10T14:40:00Z")

    def test_ticket_is_read_from_the_comment(self):
        out = [r for r in self.rows if r["Operation"] == "check-out"][0]
        self.assertEqual(out["Ticket"], "KAN-31")
        self.assertEqual(out["Operator"], "adm-ava.lin")

    def test_emergency_switch_is_two_rows_and_counts_as_resolved(self):
        em = [r for r in self.rows if r["Operation"].startswith("emergency-access")]
        self.assertEqual([r["Operation"] for r in em], ["emergency-access-on", "emergency-access-off"])
        self.assertTrue(all(r["AccountResolved"] for r in em))
        self.assertEqual(em[0]["Ticket"], "KAN-31")

    def test_rotation_failure_keeps_the_error_text(self):
        rf = [r for r in self.rows if r["Operation"] == "rotation-failed"][0]
        self.assertEqual(rf["Account"], "tier0-admin-02")
        self.assertIn("password is not the vault's", rf["ErrorText"])

    def test_secret_not_in_the_map_is_sent_unresolved(self):
        view = [r for r in self.rows if r["Operation"] == "cred-read" and "CH-WIN11-02" in r["VaultPath"]][0]
        self.assertEqual(view["Account"], "")
        self.assertFalse(view["AccountResolved"])
        self.assertIn("not in feed-config.json", self.err)

    def test_unknown_action_is_counted_never_sent(self):
        self.assertNotIn("edit", " ".join(self.ops()))
        self.assertIn('"EDIT": 1', self.err)

    def test_one_heartbeat_last(self):
        self.assertEqual(self.ops().count("heartbeat"), 1)
        self.assertEqual(self.rows[-1]["Operation"], "heartbeat")
        self.assertEqual(self.rows[-1]["TimeGenerated"], NOW)

    def test_every_row_has_exactly_the_table_columns(self):
        cols = {"TimeGenerated", "Operation", "Account", "AccountResolved", "Library", "VaultPath",
                "RequestId", "RemoteAddress", "VaultActor", "TokenPolicies", "SourceHost",
                "Ticket", "Operator", "ErrorText"}
        for r in self.rows:
            self.assertEqual(set(r), cols)

    def test_unconfirmed_config_warns(self):
        self.assertIn("not confirmed", self.err)


class WrongInputIsRefused(unittest.TestCase):
    def _run(self, records=None, cfg=None):
        with tempfile.TemporaryDirectory() as d:
            ip = os.path.join(d, "a.json")
            with open(ip, "w", encoding="utf-8") as fh:
                json.dump(records, fh)
            argv = ["build", "--input", ip, "--now", NOW]
            if cfg is not None:
                cp = os.path.join(d, "c.json")
                with open(cp, "w", encoding="utf-8") as fh:
                    json.dump(cfg, fh)
                argv += ["--config", cp]
            return build(argv)

    def test_time_without_zone_is_refused(self):
        rc, _, err = self._run([{"action": "CHECKOUT", "dateRecorded": "2026-12-10T14:00:00", "secretName": "x"}])
        self.assertEqual(rc, 2)
        self.assertIn("no time zone", err)

    def test_config_with_an_unknown_operation_is_refused(self):
        with open(feed.DEFAULT_CONFIG, encoding="utf-8") as fh:
            cfg = json.load(fh)
        cfg["actions"]["CHECKOUT"] = "checkout"   # typo: the rule matches "check-out"
        rc, _, err = self._run([], cfg)
        self.assertEqual(rc, 2)
        self.assertIn("unknown Operation", err)

    def test_not_a_list_is_refused(self):
        rc, _, err = self._run({"oops": 1})
        self.assertEqual(rc, 2)

    def test_rest_wrapper_is_accepted(self):
        rc, out, _ = self._run({"records": [{"action": "CHECKIN", "dateRecorded": "2026-12-10T14:00:00Z",
                                             "secretName": "DC01 - tier0-admin-01"}]})
        self.assertEqual(rc, 0)
        self.assertEqual(json.loads(out)[0]["Operation"], "check-in")


class Send(unittest.TestCase):
    def test_send_is_a_dry_run_without_yes(self):
        rc, out, _ = build(["send", "--input", SAMPLE, "--now", NOW,
                            "--endpoint", "https://dce-idlab-abcd.eastus2-1.ingest.monitor.azure.com",
                            "--dcr-id", "dcr-" + "0" * 32])
        self.assertEqual(rc, 0)
        self.assertIn("DRY RUN", out)

    def test_bad_endpoint_is_refused(self):
        rc, _, err = build(["send", "--input", SAMPLE, "--endpoint", "https://example.com", "--dcr-id", "dcr-" + "0" * 32])
        self.assertEqual(rc, 2)
        self.assertIn("--endpoint", err)

    def test_post_names_the_missing_role_on_403(self):
        def opener(req, timeout):
            raise urllib.error.HTTPError(req.full_url, 403, "Forbidden", {}, None)
        with self.assertRaises(feed.FeedError) as cm:
            feed.post([{}], "https://x.eastus2-1.ingest.monitor.azure.com", "dcr-" + "0" * 32,
                      "Custom-VaultCheckout", "tok", opener=opener)
        self.assertIn("Monitoring Metrics Publisher", str(cm.exception))

    def test_post_builds_the_documented_url(self):
        seen = {}

        class Resp:
            status = 204

            def __enter__(self):
                return self

            def __exit__(self, *a):
                return False

        def opener(req, timeout):
            seen["url"] = req.full_url
            seen["auth"] = req.headers["Authorization"]
            return Resp()
        st = feed.post([{"a": 1}], "https://x.eastus2-1.ingest.monitor.azure.com/", "dcr-" + "1" * 32,
                       "Custom-VaultCheckout", "tok", opener=opener)
        self.assertEqual(st, 204)
        self.assertEqual(seen["url"], "https://x.eastus2-1.ingest.monitor.azure.com/dataCollectionRules/dcr-"
                         + "1" * 32 + "/streams/Custom-VaultCheckout?api-version=2023-01-01")
        self.assertEqual(seen["auth"], "Bearer tok")


if __name__ == "__main__":
    unittest.main()
