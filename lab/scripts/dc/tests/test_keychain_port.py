"""The Mac-only Keychain reads, ported to the Windows PC (keychain_shim.py).

    python3 -I -m unittest discover -s lab/scripts/dc/tests -p 'test_keychain_port.py' -v

No Keychain, no Credential Manager, no Azure: a fake wincred keeps items as
files (CONTOSO_WINCRED_CMD), and PATH is cut down so no `security` is found.
Checked for each ported script:
  * on a Mac (`security` on PATH) it still runs `security`, unchanged;
  * without `security` it runs keychain_shim.py with the same arguments;
  * run-on-dc.py's `keychain:<service>` secret comes back from the PC store.
"""
import importlib.util
import os
import subprocess
import sys
import tempfile
import textwrap
import unittest
from unittest import mock

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
SHIM = os.path.join(REPO, "lab", "scripts", "demo", "signin", "keychain_shim.py")
SCRIPTS = {
    "run-on-dc": os.path.join(REPO, "lab", "scripts", "dc", "run-on-dc.py"),
    "rotate-build-admin": os.path.join(REPO, "lab", "scripts", "dc", "rotate-build-admin.py"),
    "rotate-tier-admin": os.path.join(REPO, "lab", "scripts", "dc", "rotate-tier-admin.py"),
    "snlib": os.path.join(REPO, "lab", "servicenow", "snlib.py"),
}
FAKE = textwrap.dedent('''
    import os, sys
    store, op, svc = os.environ["FAKE_STORE"], sys.argv[1], sys.argv[2]
    hits = sorted(n for n in os.listdir(store) if n.startswith(svc + "@"))
    if op != "read" or not hits: sys.exit(44)
    sys.stdout.buffer.write(open(os.path.join(store, hits[0]), "rb").read())
''')


def load(name):
    spec = importlib.util.spec_from_file_location(name.replace("-", "_"), SCRIPTS[name])
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


class Selection(unittest.TestCase):
    def setUp(self):
        self.env = mock.patch.dict(os.environ, {}, clear=False)
        self.env.start()
        os.environ.pop("CONTOSO_SECURITY_BIN", None)

    def tearDown(self):
        self.env.stop()

    def test_mac_keeps_security(self):
        for name in SCRIPTS:
            mod = load(name)
            with mock.patch.object(mod.shutil, "which", lambda b: "/usr/bin/security" if b == "security" else None):
                self.assertEqual(mod.security_cmd(), ["security"], name)

    def test_pc_uses_the_shim(self):
        for name in SCRIPTS:
            mod = load(name)
            with mock.patch.object(mod.shutil, "which", lambda b: None):
                cmd = mod.security_cmd()
            self.assertEqual(cmd[:2], [sys.executable, "-I"], name)
            self.assertEqual(os.path.normcase(cmd[2]), os.path.normcase(SHIM), name)
            self.assertTrue(os.path.exists(cmd[2]), name)

    def test_override_wins(self):
        os.environ["CONTOSO_SECURITY_BIN"] = "/opt/fake/security"
        for name in SCRIPTS:
            self.assertEqual(load(name).security_cmd(), ["/opt/fake/security"], name)


class RunOnDcSecretFromThePc(unittest.TestCase):
    def test_keychain_ref_reads_credential_manager_through_the_shim(self):
        d = tempfile.mkdtemp()
        store = os.path.join(d, "store")
        os.mkdir(store)
        with open(os.path.join(store, "contoso-lab-dc01-admin@contosoadmin"), "w") as f:
            f.write("fake pass word")
        fake = os.path.join(d, "fake_wincred.py")
        with open(fake, "w") as f:
            f.write(FAKE)
        env = {"FAKE_STORE": store, "CONTOSO_WINCRED_CMD": '"%s" -I "%s"' % (sys.executable, fake)}
        mod = load("run-on-dc")
        with mock.patch.dict(os.environ, env), mock.patch.object(mod.shutil, "which", lambda b: None):
            os.environ.pop("CONTOSO_SECURITY_BIN", None)
            self.assertEqual(mod.resolve("keychain:contoso-lab-dc01-admin"), "fake pass word")
            with self.assertRaises(subprocess.CalledProcessError):
                mod.resolve("keychain:contoso-lab-not-there")


if __name__ == "__main__":
    unittest.main()
