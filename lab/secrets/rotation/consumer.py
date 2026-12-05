#!/usr/bin/env python3
"""consumer.py - the app that USES the rotating secret (C08, ADR 0087).

  consumer.py --vault https://kv-rot-<suffix>.vault.azure.net/ --tenant <id> --client-id <app-clinic-portal client id>

It reads the secret by NAME, with no version, so it always gets the latest
version the rotator wrote. Then it signs in to Entra as app-clinic-portal
(client credentials) to prove the value works. It prints the version id and
the result, never the value. Run it before and after a rotation: the version
changes and the sign-in keeps working. Run it with the OLD version
(--version <id>) during the 24-hour overlap: that still works too.

Reads the vault as whoever az is signed in as (Key Vault Secrets User on the
one secret, modules/secret-rotation consumer_principal_ids). Standard library
and the az CLI only.
"""
import argparse
import json
import subprocess
import sys
import urllib.parse
import urllib.request

SECRET = "clinic-portal-client-secret"


def read_secret(vault, version=None):
    sid = f"{vault.rstrip('/')}/secrets/{SECRET}" + (f"/{version}" if version else "")
    out = subprocess.run(["az", "keyvault", "secret", "show", "--id", sid, "--query", "{v: value, id: id}", "-o", "json"],
                         capture_output=True, text=True, check=True)
    d = json.loads(out.stdout)
    return d["v"], d["id"].rsplit("/", 1)[-1]


def sign_in(tenant, client_id, secret):
    body = urllib.parse.urlencode({"grant_type": "client_credentials", "client_id": client_id,
                                   "client_secret": secret, "scope": "https://graph.microsoft.com/.default"}).encode()
    req = urllib.request.Request(f"https://login.microsoftonline.com/{tenant}/oauth2/v2.0/token", data=body, method="POST")
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return r.status == 200 and "access_token" in json.loads(r.read())
    except urllib.error.HTTPError as e:
        print(f"consumer.py: sign-in refused: HTTP {e.code} {json.loads(e.read()).get('error_codes')}", file=sys.stderr)
        return False


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--vault", required=True)
    ap.add_argument("--tenant", required=True)
    ap.add_argument("--client-id", required=True)
    ap.add_argument("--version", help="read this version instead of the latest (the overlap check)")
    a = ap.parse_args(argv)
    value, version = read_secret(a.vault, a.version)
    ok = sign_in(a.tenant, a.client_id, value)
    del value
    print(f"consumer.py: secret version {version}: sign-in {'OK' if ok else 'REFUSED'}")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
