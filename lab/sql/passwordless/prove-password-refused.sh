#!/usr/bin/env bash
# =============================================================================
# lab/sql/passwordless/prove-password-refused.sh <server_fqdn> (C02, ADR 0081)
#
# Tries ONE SQL-authentication login with a made-up user and password. With
# Microsoft Entra-only authentication the server must refuse it. The password
# is random and thrown away; no real credential is used or stored.
# Pass = the login is refused. Fail = it connected (or the server was not
# reached, which proves nothing).
# Needs go-sqlcmd (sqlcmd --version shows "sqlcmd: v1...").
# =============================================================================
set -uo pipefail
server="${1:?usage: prove-password-refused.sh <server>.database.windows.net}"
pw="$(head -c 24 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c 20)Aa1!"
out="$(SQLCMDPASSWORD="$pw" sqlcmd -S "tcp:${server},1433" -d master -U probe_sql_login -Q "SELECT 1" -l 30 2>&1)"
rc=$?
echo "$out" | sed -e "s/${pw}/<random>/g"
if [[ $rc -eq 0 ]]; then
  echo "FAIL: a SQL-authentication login connected. Entra-only is NOT in force." >&2
  exit 1
fi
if grep -qi "Login failed" <<<"$out"; then
  echo "PASS: the server refused the password login (Entra-only)."
  exit 0
fi
echo "INCONCLUSIVE: the login did not reach the sign-in step (firewall or name?). Fix that and run again." >&2
exit 2
