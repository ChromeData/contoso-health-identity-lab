"""Unit tests for portal_config.py (stdlib only, no network):
    python3 -I -m unittest discover -s lab/external-id/portal-app/tests -v
"""
import os
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import portal_config as pc  # noqa: E402

GOOD = {"PORTAL_TENANT_SUBDOMAIN": "contosohealthpatients", "PORTAL_CLIENT_ID": "44444444-4444-4444-4444-444444444444"}


class LoadTests(unittest.TestCase):
    def test_good_settings(self):
        cfg = pc.load(dict(GOOD))
        self.assertEqual(cfg["authority"], "https://contosohealthpatients.ciamlogin.com/")
        self.assertEqual(cfg["redirect_uri"], "http://localhost:24500/auth/callback")

    def test_workforce_authority_is_never_built(self):
        self.assertNotIn("login.microsoftonline.com", pc.load(dict(GOOD))["authority"])

    def test_bad_subdomain_is_refused(self):
        for bad in ("", "contoso.onmicrosoft.com", "x" * 27, "../evil"):
            with self.subTest(bad=bad):
                with self.assertRaises(pc.ConfigError):
                    pc.load(dict(GOOD, PORTAL_TENANT_SUBDOMAIN=bad))

    def test_bad_client_id_is_refused(self):
        with self.assertRaises(pc.ConfigError):
            pc.load(dict(GOOD, PORTAL_CLIENT_ID="not-a-guid"))

    def test_port_outside_lab_range_is_refused(self):
        # Deliberately wrong: a port outside 24000-24999.
        with self.assertRaises(pc.ConfigError):
            pc.load(dict(GOOD, PORTAL_PORT="8080"))


class ClaimTests(unittest.TestCase):
    def test_custom_attribute_is_shown_by_its_short_name(self):
        claims = {"name": "Pat Doe", "email": "pat@example.com", "extension_abc123_PreferredClinic": "Riverside",
                  "oid": "secret-ish-id", "tid": "tenant-id"}
        self.assertEqual(pc.shown_claims(claims), {"name": "Pat Doe", "email": "pat@example.com", "PreferredClinic": "Riverside"})

    def test_ids_are_not_shown(self):
        shown = pc.shown_claims({"oid": "1", "sub": "2", "tid": "3"})
        self.assertEqual(shown, {})

    def test_emails_array_fallback(self):
        self.assertEqual(pc.shown_claims({"emails": ["a@example.com"]}), {"email": "a@example.com"})

    def test_token_for_another_app_is_refused(self):
        self.assertTrue(pc.same_tenant({"aud": GOOD["PORTAL_CLIENT_ID"], "sub": "x"}, GOOD["PORTAL_CLIENT_ID"]))
        self.assertFalse(pc.same_tenant({"aud": "55555555-5555-5555-5555-555555555555", "sub": "x"}, GOOD["PORTAL_CLIENT_ID"]))
        self.assertFalse(pc.same_tenant({"aud": GOOD["PORTAL_CLIENT_ID"]}, GOOD["PORTAL_CLIENT_ID"]))


if __name__ == "__main__":
    unittest.main()
