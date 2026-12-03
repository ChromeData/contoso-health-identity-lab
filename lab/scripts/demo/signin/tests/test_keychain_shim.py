"""Tests for keychain_shim.py: the macOS `security` calls on Windows Credential Manager.

    python3 -I -m unittest discover -s lab/scripts/demo/signin/tests -p 'test_keychain_shim.py' -v

The default tests run anywhere (CI is Linux): CONTOSO_WINCRED_CMD points the
shim at a fake wincred that keeps each item as a file. Set
CONTOSO_SHIM_LIVE=1 on the Windows PC (Windows Python or WSL) to add one
round trip through the REAL Credential Manager with a throwaway item that
holds no secret and is deleted at the end.
"""
import os
import subprocess
import sys
import tempfile
import textwrap
import unittest
import uuid

HERE = os.path.dirname(os.path.abspath(__file__))
SHIM = os.path.join(HERE, "..", "keychain_shim.py")

FAKE = textwrap.dedent('''
    import os, sys
    store, op, svc = os.environ["FAKE_STORE"], sys.argv[1], sys.argv[2]
    acct = sys.argv[3] if len(sys.argv) > 3 else ""
    with open(os.path.join(store, "argv.log"), "a") as log:
        log.write(" ".join(sys.argv[1:]) + "\\n")
    def path(a): return os.path.join(store, svc + "@" + a)
    names = [n for n in os.listdir(store) if n.startswith(svc + "@")]
    if op == "read":
        hit = path(acct) if acct else (os.path.join(store, sorted(names)[0]) if names else None)
        if not hit or not os.path.exists(hit): sys.exit(44)
        sys.stdout.buffer.write(open(hit, "rb").read())
    elif op == "write":
        open(path(acct), "wb").write(sys.stdin.buffer.read())
    elif op == "delete":
        hits = [path(acct)] if acct else [os.path.join(store, n) for n in names]
        hits = [h for h in hits if os.path.exists(h)]
        if not hits: sys.exit(44)
        for h in hits: os.remove(h)
''')


class ShimWithFakeStore(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()
        fake = os.path.join(self.d, "fake_wincred.py")
        with open(fake, "w") as f:
            f.write(FAKE)
        self.store = os.path.join(self.d, "store")
        os.mkdir(self.store)
        self.env = dict(os.environ, FAKE_STORE=self.store,
                        CONTOSO_WINCRED_CMD='"%s" -I "%s"' % (sys.executable, fake))

    def shim(self, *args, stdin=None):
        return subprocess.run([sys.executable, "-I", SHIM, *args], input=stdin, capture_output=True, text=True, env=self.env)

    def put(self, svc, acct, value):
        with open(os.path.join(self.store, svc + "@" + acct), "w") as f:
            f.write(value)

    def argv_log(self):
        p = os.path.join(self.store, "argv.log")
        return open(p).read() if os.path.exists(p) else ""

    def test_find_prints_the_value_and_a_newline_like_security(self):
        self.put("contoso-lab-dc01-admin", "contosoadmin", "s3cret value")
        r = self.shim("find-generic-password", "-s", "contoso-lab-dc01-admin", "-w")
        self.assertEqual((r.returncode, r.stdout), (0, "s3cret value\n"))
        self.assertNotIn("s3cret", r.stderr)

    def test_find_with_account(self):
        self.put("svc", "a", "one")
        self.put("svc", "b", "two")
        r = self.shim("find-generic-password", "-s", "svc", "-a", "b", "-w")
        self.assertEqual(r.stdout, "two\n")

    def test_missing_item_exits_44_like_security(self):
        r = self.shim("find-generic-password", "-s", "nothing-here", "-w")
        self.assertEqual((r.returncode, r.stdout), (44, ""))

    def test_find_without_w_is_refused(self):
        self.put("svc", "a", "one")
        r = self.shim("find-generic-password", "-s", "svc")
        self.assertEqual(r.returncode, 1)
        self.assertEqual(r.stdout, "")

    def test_interactive_add_writes_on_stdin_and_reads_back(self):
        line = 'add-generic-password -U -s contoso-lab-operator-key -a operator -l "Contoso Lab Operator private key (base64 PEM)" -w QUJD+/==\n'
        r = self.shim("-i", stdin=line)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(open(os.path.join(self.store, "contoso-lab-operator-key@operator")).read(), "QUJD+/==")
        self.assertNotIn("QUJD", self.argv_log())          # the value never was an argument of wincred

    def test_interactive_add_keeps_quotes_spaces_and_a_leading_dash(self):
        r = self.shim("-i", stdin='add-generic-password -U -s svc -a acct -w "-pa ss\\"word"\n')
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(open(os.path.join(self.store, "svc@acct")).read(), '-pa ss"word')

    def test_interactive_delete(self):
        self.put("svc", "acct", "x")
        r = self.shim("-i", stdin="delete-generic-password -s svc -a acct\n")
        self.assertEqual(r.returncode, 0)
        self.assertFalse(os.path.exists(os.path.join(self.store, "svc@acct")))

    def test_delete_missing_exits_44(self):
        self.assertEqual(self.shim("delete-generic-password", "-s", "nothing").returncode, 44)

    def test_secret_in_argv_is_refused(self):
        r = self.shim("add-generic-password", "-s", "svc", "-a", "a", "-w", "leaked")
        self.assertEqual(r.returncode, 2)
        self.assertEqual(self.argv_log(), "")

    def test_add_without_account_is_refused(self):
        r = self.shim("-i", stdin="add-generic-password -U -s svc -w value\n")
        self.assertNotEqual(r.returncode, 0)


@unittest.skipUnless(os.environ.get("CONTOSO_SHIM_LIVE") == "1", "set CONTOSO_SHIM_LIVE=1 on the Windows PC")
class ShimLiveRoundTrip(unittest.TestCase):
    def test_round_trip_through_credential_manager(self):
        svc = "contoso-lab-selftest-" + uuid.uuid4().hex[:8]
        env = {k: v for k, v in os.environ.items() if k != "CONTOSO_WINCRED_CMD"}
        run = lambda *a, stdin=None: subprocess.run([sys.executable, "-I", SHIM, *a], input=stdin, capture_output=True, text=True, env=env)
        try:
            self.assertEqual(run("find-generic-password", "-s", svc, "-w").returncode, 44)
            self.assertEqual(run("-i", stdin="add-generic-password -U -s %s -a selftest -w not-a-secret\n" % svc).returncode, 0)
            r = run("find-generic-password", "-s", svc, "-w")
            self.assertEqual((r.returncode, r.stdout), (0, "not-a-secret\n"))
        finally:
            run("delete-generic-password", "-s", svc)
        self.assertEqual(run("find-generic-password", "-s", svc, "-w").returncode, 44)


if __name__ == "__main__":
    unittest.main()
