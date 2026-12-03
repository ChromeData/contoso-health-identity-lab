"""keychain_shim.py - the macOS `security` calls the lab uses, on Windows Credential Manager.

The lab's scripts were written on a Mac. They read and write secrets with
`security`, in three forms only:

    security find-generic-password -s SERVICE [-a ACCOUNT] -w   the secret on STDOUT
    security delete-generic-password -s SERVICE [-a ACCOUNT]
    security -i        one command per STDIN line, e.g.
                       add-generic-password -U -s SERVICE -a ACCOUNT [-l LABEL] -w VALUE

A Windows PC has no `security`. This file answers the same calls from Windows
Credential Manager through wincred.py (the items are named
contoso-lab:<service>:<account>, as the Mac-to-PC transfer wrote them), so a
caller changes only WHICH command it runs, never how:

    python3 -I keychain_shim.py find-generic-password -s contoso-lab-dc01-admin -w

Where wincred.py runs:
  * Windows Python (sys.platform win32): in this process's own interpreter.
  * WSL (Linux on the Windows PC): Windows Python through WSL interop
    (python.exe or py.exe on PATH, or CONTOSO_WIN_PYTHON), with the Windows
    path of wincred.py. Credential Manager is a Windows store; Linux Python
    cannot open it.
  * CONTOSO_WINCRED_CMD (tests only): a command line that replaces the above.

Same exit codes as `security`: 0, 44 (no such item), 1 (any other failure).
A secret is never an argument of a child process and never goes to STDERR.
The `-i` form exists so a value can arrive on STDIN; a secret in argv
(`add-generic-password ... -w VALUE` as arguments) is refused.
Standard library only.
"""
import os
import shlex
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
WINCRED = os.path.join(HERE, "wincred.py")
NOT_FOUND = 44


def is_wsl():
    try:
        with open("/proc/version", encoding="utf-8") as f:
            return "microsoft" in f.read().lower()
    except OSError:
        return False


def wincred_cmd():
    """The command that runs wincred.py on this machine (a list)."""
    override = os.environ.get("CONTOSO_WINCRED_CMD")
    if override:
        return shlex.split(override)
    if sys.platform == "win32":
        return [sys.executable, "-I", WINCRED]
    if is_wsl():
        py = os.environ.get("CONTOSO_WIN_PYTHON") or shutil.which("python.exe")
        extra = []
        if not py and shutil.which("py.exe"):
            py, extra = shutil.which("py.exe"), ["-3"]
        if not py:
            die("no Windows Python found from WSL (install it, or set CONTOSO_WIN_PYTHON)")
        win_path = subprocess.run(["wslpath", "-w", WINCRED], capture_output=True, text=True, check=True).stdout.strip()
        return [py, *extra, "-I", win_path]
    die("no secret store: this is neither macOS (use `security`), Windows nor WSL")


def die(msg, code=1):
    sys.stderr.write("keychain_shim: %s\n" % msg)
    sys.exit(code)


def call(args, secret=None):
    """Run wincred.py. Returns (exit code, stdout bytes). STDERR is dropped: it never holds a secret, but keep it quiet."""
    r = subprocess.run(wincred_cmd() + args, input=secret, capture_output=True)
    return r.returncode, r.stdout


def options(argv, valued, flags=()):
    """Parse options the way `security` takes them: `valued` take the next word, `flags` take none."""
    out, i = {}, 0
    while i < len(argv):
        a = argv[i]
        if a in flags:
            out[a] = True
            i += 1
            continue
        if a not in valued or i + 1 >= len(argv):
            die("unsupported option %s" % a)
        out[a] = argv[i + 1]
        i += 2
    if "-s" not in out:
        die("-s SERVICE is required")
    return out


def find(argv):
    o = options(argv, ("-s", "-a"), ("-w",))
    if o.get("-w") is not True:
        die("only `find-generic-password ... -w` is supported (the secret, nothing else)")
    rc, out = call(["read", o["-s"]] + ([o["-a"]] if o.get("-a") else []))
    if rc == NOT_FOUND:
        sys.exit(NOT_FOUND)
    if rc != 0:
        die("could not read %s (wincred exit %d)" % (o["-s"], rc))
    sys.stdout.buffer.write(out + b"\n")   # `security -w` ends the value with a newline


def delete(argv):
    o = options(argv, ("-s", "-a"))
    rc, _ = call(["delete", o["-s"]] + ([o["-a"]] if o.get("-a") else []))
    if rc not in (0, NOT_FOUND):
        die("could not delete %s (wincred exit %d)" % (o["-s"], rc))
    return rc


def add(argv):
    o = options(argv, ("-s", "-a", "-l", "-w"), ("-U",))
    value = o.get("-w")
    if not isinstance(value, str) or value == "":
        die("add-generic-password needs -w VALUE")
    if not o.get("-a"):
        die("add-generic-password needs -a ACCOUNT (Credential Manager names carry the account)")
    rc, _ = call(["write", o["-s"], o["-a"]], secret=value.encode("utf-8"))
    if rc != 0:
        die("could not write %s (wincred exit %d)" % (o["-s"], rc))
    rc, out = call(["read", o["-s"], o["-a"]])
    if rc != 0 or out != value.encode("utf-8"):
        die("%s did not read back after the write" % o["-s"])


def interactive():
    """`security -i`: one command per line on STDIN, split like a shell line."""
    worst = 0
    for line in sys.stdin.read().splitlines():
        if not line.strip():
            continue
        try:
            words = shlex.split(line)
        except ValueError:
            die("a -i line could not be split (unbalanced quotes)")
        cmd, rest = words[0], words[1:]
        if cmd == "add-generic-password":
            add(rest)
        elif cmd == "delete-generic-password":
            worst = max(worst, delete(rest))
        else:
            die("unsupported -i command %s" % cmd)
    return worst


def main(argv):
    if not argv:
        die("usage: keychain_shim.py find-generic-password|delete-generic-password ... | -i", 2)
    cmd, rest = argv[0], argv[1:]
    if cmd == "find-generic-password":
        find(rest)
        return 0
    if cmd == "delete-generic-password":
        return delete(rest)
    if cmd == "-i":
        return interactive()
    if cmd == "add-generic-password":
        die("refused: a secret in argv. Send the line on STDIN with -i", 2)
    die("unsupported command %s" % cmd, 2)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
