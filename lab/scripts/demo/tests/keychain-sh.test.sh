#!/usr/bin/env bash
# =============================================================================
# keychain-sh.test.sh - the bash side of the Keychain port (keychain.sh `kc`)
# -----------------------------------------------------------------------------
#   bash lab/scripts/demo/tests/keychain-sh.test.sh
# No Keychain, no Credential Manager, no Azure. A fake wincred keeps items as
# files (CONTOSO_WINCRED_CMD). Checks:
#   * kc runs a `security` found on PATH (the Mac, and the other tests' stubs);
#   * without `security`, kc reads and writes through keychain_shim.py;
#   * kc_epoch_of_cert_date reads an openssl -enddate on GNU or BSD date;
#   * new-operator-cert.sh stores the key through kc and never prints it.
# =============================================================================
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../../../.." && pwd)"
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
fails=0
pass() { echo "PASS  $1"; }
fail() { echo "FAIL  $1"; fails=$((fails + 1)); }
check() { if [ "$2" = "$3" ]; then pass "$1"; else fail "$1 (got '$2', want '$3')"; fi; }

mkdir -p "$WORK/store" "$WORK/bin-mac"
cat > "$WORK/fake_wincred.py" <<'PY'
import os, sys
store, op, svc = os.environ["FAKE_STORE"], sys.argv[1], sys.argv[2]
acct = sys.argv[3] if len(sys.argv) > 3 else ""
hits = sorted(n for n in os.listdir(store) if n.startswith(svc + "@"))
if op == "read":
    p = os.path.join(store, svc + "@" + acct) if acct else (os.path.join(store, hits[0]) if hits else "")
    if not p or not os.path.exists(p): sys.exit(44)
    sys.stdout.buffer.write(open(p, "rb").read())
elif op == "write":
    open(os.path.join(store, svc + "@" + acct), "wb").write(sys.stdin.buffer.read())
elif op == "delete":
    if not hits: sys.exit(44)
    for h in hits: os.remove(os.path.join(store, h))
PY
export FAKE_STORE="$WORK/store" CONTOSO_WINCRED_CMD="python3 -I $WORK/fake_wincred.py"
unset CONTOSO_SECURITY_BIN
printf 'from-the-pc' > "$WORK/store/contoso-lab-okta-token@token"

# A PATH with no `security` on it (the PC). python3 must still be found.
PC_PATH="$(dirname "$(command -v python3)"):/usr/bin:/bin"
[ ! -x /usr/bin/security ] || { echo "SKIP: this machine has /usr/bin/security (a Mac)"; exit 0; }

# 1. The PC: no `security`, so kc goes through the shim.
got="$(PATH="$PC_PATH" bash -c ". '$REPO/lab/scripts/demo/signin/keychain.sh'; kc find-generic-password -s contoso-lab-okta-token -w")"
check "kc reads Credential Manager through the shim when there is no security" "$got" "from-the-pc"
rc=0; PATH="$PC_PATH" bash -c ". '$REPO/lab/scripts/demo/signin/keychain.sh'; kc find-generic-password -s nothing-here -w" >/dev/null 2>&1 || rc=$?
check "a missing item exits 44, as security does" "$rc" "44"
printf 'add-generic-password -U -s contoso-lab-x -a acct -w "va lue"\n' | PATH="$PC_PATH" bash -c ". '$REPO/lab/scripts/demo/signin/keychain.sh'; kc -i"
check "kc -i writes the value from STDIN" "$(cat "$WORK/store/contoso-lab-x@acct")" "va lue"

# 2. The Mac (or a test stub): a `security` on PATH wins.
cat > "$WORK/bin-mac/security" <<'SH'
#!/usr/bin/env bash
echo "stub-security $*"
SH
chmod +x "$WORK/bin-mac/security"
got="$(PATH="$WORK/bin-mac:$PC_PATH" bash -c ". '$REPO/lab/scripts/demo/signin/keychain.sh'; kc find-generic-password -s s -w")"
check "kc runs security when it is on PATH (the Mac path is unchanged)" "$got" "stub-security find-generic-password -s s -w"

# 3. The certificate end date, the way lab-signin.sh reads it.
got="$(bash -c ". '$REPO/lab/scripts/demo/signin/keychain.sh'; kc_epoch_of_cert_date 'Jun  1 12:00:00 2027 GMT'")"
check "kc_epoch_of_cert_date reads an openssl end date" "$got" "1811851200"

# 4. new-operator-cert.sh on the PC: the key goes to the store, never to the screen.
export CONTOSO_OPERATOR_HOME="$WORK/op"
out="$(PATH="$PC_PATH" bash "$REPO/lab/scripts/operator/new-operator-cert.sh" 2>&1)"
key="$(cat "$WORK/store/contoso-lab-operator-key@operator" 2>/dev/null || true)"
if [ -n "$key" ] && printf '%s' "$key" | base64 -d 2>/dev/null | grep -q "PRIVATE KEY"; then pass "new-operator-cert.sh stored the key through kc"; else fail "new-operator-cert.sh stored the key through kc"; fi
[ -s "$WORK/op/operator.crt" ] && pass "the public certificate is written" || fail "the public certificate is written"
case "$out" in *"${key:0:40}"*) fail "the key was printed" ;; *) pass "the key was not printed" ;; esac

echo
[ "$fails" = 0 ] && echo "keychain-sh: all passed" || { echo "keychain-sh: $fails failed"; exit 1; }
