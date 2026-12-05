#!/usr/bin/env python3
"""ss_audit_feed.py - Delinea Secret Server audit -> VaultCheckout_CL rows.

WHY (ADR 0050): lab/kql/tier0-logon-without-checkout.kql alerts on a Tier-0
logon on DC01 that no vault check-out covers. It reads VaultCheckout_CL. The
first run fed that table from a HashiCorp Vault stand-in (ingest-vault-audit.sh);
ADR 0036 then retired the stand-in, and the rule lost its source. This script
feeds the SAME table from the real vault, so the rule works again with no
change to its query. It also emits the vault's emergency switch (Unlimited
Vault Access on/off) for lab/kql/pam-vault-emergency-access.kql.

INPUT: a JSON array of audit records, as exported from the vault (console
export, Thycotic.SecretServer, or the REST API). The field and action names
live in feed-config.json and are NOT confirmed in Delinea's public docs
(feed-config.json "confirmed": false). The script warns while that is so.

OUTPUT (build): a JSON array of VaultCheckout_CL rows, base columns plus the
v2 columns (Ticket, Operator, ErrorText), and one heartbeat row per run.
OUTPUT (send): the rows POSTed to the Logs Ingestion API (DCE + DCR from
modules/monitoring, output vault_ingestion), with an Entra token from `az`.
No shared key, no stored secret. Sending needs "Monitoring Metrics Publisher"
on the DCR (a human grant; the script names it on HTTP 403).

Usage:
  ss_audit_feed.py build --input audit.json [--config feed-config.json] [--now ISO]
  ss_audit_feed.py send  --input audit.json --endpoint URL --dcr-id dcr-<32hex>
                         [--stream Custom-VaultCheckout] [--yes]
Without --yes, send is a dry run: it builds and prints the row count only.

Exit: 0 ok - 1 HTTP failure - 2 bad input or arguments.
Stdlib only. Never prints a secret value: the audit holds none, and the
token is never written.
"""
import argparse
import datetime as dt
import json
import os
import re
import subprocess
import sys
import urllib.error
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULT_CONFIG = os.path.join(HERE, "feed-config.json")
API_VERSION = "2023-01-01"
TICKET = re.compile(r"\b(KAN-\d+|CHG\d{7})\b")
OPERATIONS = {"check-out", "check-in", "cred-read", "rotation-failed",
              "emergency-access-on", "emergency-access-off"}


class FeedError(Exception):
    pass


def load_config(path):
    with open(path, encoding="utf-8") as fh:
        cfg = json.load(fh)
    for key in ("fields", "actions", "secrets", "library", "source_host"):
        if key not in cfg:
            raise FeedError(f"{path}: missing '{key}'")
    bad = sorted(set(cfg["actions"].values()) - OPERATIONS)
    if bad:
        raise FeedError(f"{path}: unknown Operation value(s) {bad}; allowed: {sorted(OPERATIONS)}")
    return cfg


def parse_time(value):
    """Accept ISO 8601 with Z or an offset; return an aware UTC datetime."""
    if not isinstance(value, str) or not value:
        raise FeedError(f"audit time is missing or not a string: {value!r}")
    v = value.strip().replace("Z", "+00:00")
    try:
        t = dt.datetime.fromisoformat(v)
    except ValueError as e:
        raise FeedError(f"audit time is not ISO 8601: {value!r}") from e
    if t.tzinfo is None:
        raise FeedError(f"audit time has no time zone, refusing to guess: {value!r}")
    return t.astimezone(dt.timezone.utc)


def iso(t):
    return t.strftime("%Y-%m-%dT%H:%M:%SZ")


def build_rows(records, cfg, now):
    """Return (rows, stats). Unknown actions are counted, never sent."""
    f = cfg["fields"]
    secrets = {k: v for k, v in cfg["secrets"].items() if not k.startswith("_")}
    actions = {k.upper(): v for k, v in cfg["actions"].items()}
    rows, unmapped, unresolved = [], {}, 0
    for rec in records:
        if not isinstance(rec, dict):
            raise FeedError(f"audit record is not an object: {rec!r}")
        raw_action = str(rec.get(f["action"], "")).strip()
        op = actions.get(raw_action.upper())
        if op is None:
            unmapped[raw_action] = unmapped.get(raw_action, 0) + 1
            continue
        t = parse_time(rec.get(f["time"]))
        secret = str(rec.get(f["secret"], "") or "")
        account = secrets.get(secret, "")
        # Emergency rows are about the vault, not one account.
        resolved = bool(account) or op.startswith("emergency-access")
        if not resolved:
            unresolved += 1
        notes = str(rec.get(f["notes"], "") or "")
        m = TICKET.search(notes)
        folder = str(rec.get(f["folder"], "") or "")
        rows.append({
            "TimeGenerated": iso(t),
            "Operation": op,
            "Account": account,
            "AccountResolved": resolved,
            "Library": cfg["library"] + (f":{folder}" if folder else ""),
            "VaultPath": f"secret/{secret}/{raw_action.lower()}" if secret else f"vault/{raw_action.lower()}",
            "RequestId": str(rec.get(f["id"], "")),
            "RemoteAddress": str(rec.get(f["ip"], "") or ""),
            "VaultActor": str(rec.get(f["user"], "") or ""),
            "TokenPolicies": "",
            "SourceHost": cfg["source_host"],
            "Ticket": m.group(1) if m else "",
            "Operator": str(rec.get(f["user"], "") or ""),
            "ErrorText": notes[:512] if op == "rotation-failed" else "",
        })
    rows.sort(key=lambda r: r["TimeGenerated"])
    # One heartbeat per run: the rule tells a quiet vault from a dead feed.
    rows.append({
        "TimeGenerated": iso(now), "Operation": "heartbeat", "Account": "",
        "AccountResolved": True, "Library": cfg["library"], "VaultPath": "",
        "RequestId": "", "RemoteAddress": "", "VaultActor": "", "TokenPolicies": "",
        "SourceHost": cfg["source_host"], "Ticket": "", "Operator": "", "ErrorText": "",
    })
    return rows, {"records": len(records), "rows": len(rows), "unmapped": unmapped,
                  "unresolved": unresolved}


def read_records(path):
    with open(path, encoding="utf-8") as fh:
        data = json.load(fh)
    # The REST API wraps lists in {"records": [...]}; an export is a bare list.
    if isinstance(data, dict) and isinstance(data.get("records"), list):
        data = data["records"]
    if not isinstance(data, list):
        raise FeedError(f"{path}: expected a JSON array of audit records")
    return data


def get_token():
    out = subprocess.run(
        ["az", "account", "get-access-token", "--resource", "https://monitor.azure.com",
         "--query", "accessToken", "-o", "tsv", "--only-show-errors"],
        capture_output=True, text=True, check=False)
    tok = out.stdout.strip()
    if out.returncode != 0 or not tok:
        raise FeedError("no token from `az account get-access-token` (run `az login` in WSL first)")
    return tok


def post(rows, endpoint, dcr_id, stream, token, opener=urllib.request.urlopen):
    url = f"{endpoint.rstrip('/')}/dataCollectionRules/{dcr_id}/streams/{stream}?api-version={API_VERSION}"
    req = urllib.request.Request(url, data=json.dumps(rows).encode("utf-8"), method="POST",
                                 headers={"Authorization": f"Bearer {token}",
                                          "Content-Type": "application/json"})
    try:
        with opener(req, timeout=60) as resp:
            return resp.status
    except urllib.error.HTTPError as e:
        if e.code == 403:
            raise FeedError("HTTP 403: your identity lacks 'Monitoring Metrics Publisher' on the DCR "
                            "(a human grant; see lab/scripts/monitoring/ingest-vault-audit.sh)") from e
        raise FeedError(f"HTTP {e.code} from the Logs Ingestion API") from e


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    for name in ("build", "send"):
        p = sub.add_parser(name)
        p.add_argument("--input", required=True)
        p.add_argument("--config", default=DEFAULT_CONFIG)
        p.add_argument("--now", help="ISO time for the heartbeat row (tests); default: now")
        if name == "send":
            p.add_argument("--endpoint", default=os.environ.get("VAULT_INGEST_ENDPOINT", ""))
            p.add_argument("--dcr-id", default=os.environ.get("VAULT_INGEST_DCR_ID", ""))
            p.add_argument("--stream", default="Custom-VaultCheckout")
            p.add_argument("--yes", action="store_true", help="really send (default: dry run)")
    a = ap.parse_args(argv)
    try:
        cfg = load_config(a.config)
        if not cfg.get("confirmed"):
            print("WARNING: feed-config.json is not confirmed against a real export yet "
                  "(field and action names); unmapped actions are counted, not sent", file=sys.stderr)
        now = parse_time(a.now) if a.now else dt.datetime.now(dt.timezone.utc)
        rows, stats = build_rows(read_records(a.input), cfg, now)
        if stats["unmapped"]:
            print(f"unmapped actions (not sent): {json.dumps(stats['unmapped'], sort_keys=True)}", file=sys.stderr)
        if stats["unresolved"]:
            print(f"WARNING: {stats['unresolved']} row(s) name a secret not in feed-config.json 'secrets': "
                  "sent with AccountResolved=false (the rule treats them as uncovered)", file=sys.stderr)
        if a.cmd == "build":
            json.dump(rows, sys.stdout, indent=1)
            print()
            return 0
        if not re.match(r"^https://[a-z0-9-]+\.[a-z0-9-]+-\d\.ingest\.monitor\.azure\.com/?$", a.endpoint or ""):
            raise FeedError("--endpoint must be the DCE logs ingestion endpoint (terraform output vault_ingestion)")
        if not re.match(r"^dcr-[0-9a-f]{32}$", a.dcr_id or ""):
            raise FeedError("--dcr-id must be the DCR immutable id (dcr-<32 hex>)")
        if not a.yes:
            print(f"DRY RUN: {len(rows)} row(s) built from {stats['records']} record(s); nothing sent (add --yes)")
            return 0
        status = post(rows, a.endpoint, a.dcr_id, a.stream, get_token())
        print(f"sent {len(rows)} row(s) to {a.stream}: HTTP {status}")
        return 0
    except FeedError as e:
        print(f"ss_audit_feed.py: {e}", file=sys.stderr)
        return 1 if str(e).startswith("HTTP") else 2
    except (OSError, json.JSONDecodeError) as e:
        print(f"ss_audit_feed.py: {e}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
