# shellcheck shell=bash
# =============================================================================
# keychain.sh - one `kc` function for the lab's bash scripts: the macOS
# `security` command on a Mac, Windows Credential Manager on the Windows PC.
# -----------------------------------------------------------------------------
#   . "<repo>/lab/scripts/demo/signin/keychain.sh"
#   v="$(kc find-generic-password -s contoso-lab-okta-token -w)"
#   printf 'add-generic-password -U -s %s -a %s -w %s\n' "$svc" "$acct" "$v" | kc -i
#
# Order: CONTOSO_SECURITY_BIN (tests), then `security` on PATH (the Mac, and
# the stubs the shell tests put on PATH), then keychain_shim.py (Git Bash or
# WSL on the PC). The shim takes the same arguments and gives the same exit
# codes (44 = no such item); a value travels on STDIN or STDOUT only.
# =============================================================================
KC_SHIM="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/keychain_shim.py"
kc() {
  if [ -n "${CONTOSO_SECURITY_BIN:-}" ]; then "$CONTOSO_SECURITY_BIN" "$@"
  elif command -v security >/dev/null 2>&1; then security "$@"
  else "${CONTOSO_PYTHON:-python3}" -I "$KC_SHIM" "$@"
  fi
}
# Seconds since 1970 for an `openssl x509 -enddate` value ("Jun  1 12:00:00 2027 GMT"):
# BSD date on the Mac, GNU date in WSL and Git Bash.
kc_epoch_of_cert_date() {
  date -j -f '%b %e %T %Y %Z' "$1" +%s 2>/dev/null || date -d "$1" +%s
}
