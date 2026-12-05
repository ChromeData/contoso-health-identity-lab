"""Offline tests for the rotation logic (C08, ADR 0087). Run:
python3 -I -m unittest discover -s lab/secrets/rotation/tests -v

Fakes stand in for Graph and Key Vault. The cases that matter:
  * a normal rotation adds one password, writes one version, retires nothing
    inside the overlap window, and the old password still works;
  * a later rotation retires the password replaced more than 24 h ago;
  * Graph refuses the add: nothing changes, the old password still works;
  * Key Vault refuses the write: the new password is removed again, the old
    password and version still work (the "failed rotation" drill);
  * a password Key Vault does not know about is reported, never deleted;
  * no log line ever holds a secret value.
"""
import datetime as dt
import os
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import rotator  # noqa: E402

T0 = dt.datetime(2026, 12, 5, 9, 0, tzinfo=dt.timezone.utc)
APP = "aaaaaaaa-0000-4000-8000-0000000000e1"


class FakeGraph:
    def __init__(self):
        self.passwords = {}  # keyId -> {"secretText", "end"}
        self.n = 0
        self.fail_add = False
        self.fail_remove = False

    def add_password(self, app, name, end):
        if self.fail_add:
            raise PermissionError("Authorization_RequestDenied")
        self.n += 1
        kid = f"k{self.n}"
        self.passwords[kid] = {"secretText": f"s3cr3t-value-{self.n}", "end": end}
        return {"keyId": kid, "secretText": self.passwords[kid]["secretText"]}

    def remove_password(self, app, kid):
        if self.fail_remove:
            raise ConnectionError("graph down")
        del self.passwords[kid]

    def list_passwords(self, app):
        return [{"keyId": k} for k in self.passwords]

    def works(self, value):  # an Entra sign-in with this secret succeeds
        return any(p["secretText"] == value for p in self.passwords.values())


class FakeVault:
    def __init__(self, clock):
        self.versions = []  # dicts: version, value, created, tags
        self.clock = clock
        self.fail_set = False

    def set_secret(self, name, value, expires_on, tags):
        if self.fail_set:
            raise PermissionError("Forbidden")
        v = f"v{len(self.versions) + 1}"
        self.versions.append({"version": v, "value": value, "created": self.clock(), "tags": dict(tags)})
        return v

    def list_versions(self, name):
        return [{"version": v["version"], "created": v["created"], "tags": v["tags"]} for v in self.versions]

    def latest(self):  # what a consumer reading the version-less URI gets
        return self.versions[-1]["value"] if self.versions else None


class Rotation(unittest.TestCase):
    def setUp(self):
        self.now = T0
        self.graph = FakeGraph()
        self.vault = FakeVault(lambda: self.now)
        self.logs = []

    def rotate(self, **kw):
        return rotator.rotate(graph=self.graph, vault=self.vault, app_object_id=APP,
                              secret_name="clinic-portal-client-secret", now=self.now,
                              emit=self.logs.append, **kw)

    def test_first_rotation_creates_version_one(self):
        r = self.rotate()
        self.assertTrue(r.ok)
        self.assertEqual(len(self.vault.versions), 1)
        self.assertTrue(self.graph.works(self.vault.latest()))

    def test_rotation_keeps_old_password_inside_overlap(self):
        self.rotate()
        old = self.vault.latest()
        self.now = T0 + dt.timedelta(days=30)
        r = self.rotate()
        self.assertTrue(r.ok)
        self.assertNotEqual(self.vault.latest(), old)
        self.assertTrue(self.graph.works(old), "old secret must keep working during the overlap")
        self.assertTrue(self.graph.works(self.vault.latest()))
        self.assertEqual(r.retired, [])

    def test_next_rotation_retires_the_password_replaced_long_ago(self):
        self.rotate()
        first = self.vault.latest()
        self.now = T0 + dt.timedelta(days=30)
        self.rotate()
        self.now = T0 + dt.timedelta(days=60)
        r = self.rotate()
        self.assertFalse(self.graph.works(first))
        self.assertEqual(r.retired, ["k1"])
        self.assertEqual(len(self.graph.passwords), 2)

    def test_graph_refuses_the_add_nothing_changes(self):
        self.rotate()
        old = self.vault.latest()
        self.graph.fail_add = True
        self.now = T0 + dt.timedelta(days=30)
        r = self.rotate()
        self.assertFalse(r.ok)
        self.assertEqual(self.vault.latest(), old)
        self.assertTrue(self.graph.works(old))
        self.assertEqual(len(self.vault.versions), 1)

    def test_vault_refuses_the_write_new_password_undone_old_still_works(self):
        self.rotate()
        old = self.vault.latest()
        self.vault.fail_set = True
        self.now = T0 + dt.timedelta(days=30)
        r = self.rotate()
        self.assertFalse(r.ok)
        self.assertIn("set_secret", r.error)
        self.assertEqual(self.vault.latest(), old)
        self.assertTrue(self.graph.works(old))
        self.assertEqual(list(self.graph.passwords), ["k1"], "the half-made password must be removed")

    def test_unknown_password_is_reported_not_deleted(self):
        self.rotate()
        self.graph.passwords["by-hand"] = {"secretText": "x", "end": T0}
        self.now = T0 + dt.timedelta(days=90)
        r = self.rotate()
        self.assertIn("by-hand", r.kept_unknown)
        self.assertIn("by-hand", self.graph.passwords)

    def test_no_log_line_holds_a_secret_value(self):
        self.rotate()
        self.now = T0 + dt.timedelta(days=30)
        self.rotate()
        self.vault.fail_set = True
        self.rotate()
        for line in self.logs:
            self.assertNotIn("s3cr3t-value", line)

    def test_validity_outside_policy_is_refused(self):
        with self.assertRaises(ValueError):
            self.rotate(validity_days=365)


if __name__ == "__main__":
    unittest.main()
