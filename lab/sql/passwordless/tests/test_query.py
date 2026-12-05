"""Offline tests for the clinic-reports app (C02). Run:
python3 -I -m unittest discover -s lab/sql/passwordless/tests -v
"""
import os
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "app"))
import query  # noqa: E402

SERVER = "sql-contoso-clinic.database.windows.net"
CID = "33333333-3333-4333-8333-333333333333"


class ConnectionString(unittest.TestCase):
    def test_uses_the_managed_identity_and_no_secret(self):
        cs = query.connection_string(SERVER, "clinic-reports", CID)
        self.assertIn("Authentication=ActiveDirectoryMSI", cs)
        self.assertIn(f"UID={CID}", cs)
        self.assertIn("Encrypt=yes", cs)
        self.assertNotIn("TrustServerCertificate=yes", cs)
        for word in ("Password", "PWD", "Pwd"):
            self.assertNotIn(word, cs)

    def test_injection_into_the_string_is_refused(self):
        with self.assertRaises(ValueError):
            query.connection_string(SERVER, "clinic-reports;Password=x", CID)

    def test_non_azure_host_is_refused(self):
        with self.assertRaises(ValueError):
            query.connection_string("evil.example.com", "clinic-reports", CID)

    def test_missing_values_exit_2(self):
        for k in ("SQL_SERVER", "SQL_DATABASE", "AZURE_CLIENT_ID"):
            os.environ.pop(k, None)
        self.assertEqual(query.main(), 2)


if __name__ == "__main__":
    unittest.main()
