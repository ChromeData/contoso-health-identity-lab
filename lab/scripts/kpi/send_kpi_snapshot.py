#!/usr/bin/env python3
"""send_kpi_snapshot.py - send one KPI snapshot to IdentityKpi_CL (C06, ADR 0085).

  send_kpi_snapshot.py <snapshot.json> --dry-run
  send_kpi_snapshot.py <snapshot.json> --endpoint <dce logs ingestion url> --dcr <immutable id>

The snapshot is a file 08-Measure-KPIs.ps1 wrote to lab/evidence/kpis/. Each
KPI becomes one row. A KPI that was not measured keeps its status and gets no
Value: it is never sent as 0.

Sign-in: the Logs Ingestion API needs an Entra token for
https://monitor.azure.com with Monitoring Metrics Publisher on the DCR
(modules/identity-kpi-monitoring, kpi_sender_principal_ids). The script asks
the az CLI for it (`az account get-access-token`); it stores nothing.
Standard library only.
"""
import argparse
import hashlib
import json
import subprocess
import sys
import urllib.request

STREAM = "Custom-IdentityKpi"
API_VERSION = "2023-01-01"


def rows_from_snapshot(path):
    raw = open(path, "rb").read()
    snap = json.loads(raw)
    if snap.get("schema") != "contoso-identity-kpis/v1":
        raise ValueError(f"{path}: not a contoso-identity-kpis/v1 snapshot")
    sha = hashlib.sha256(raw).hexdigest()
    rows = []
    for name, k in sorted(snap["kpis"].items()):
        status = k.get("status", "failed")
        row = {
            "TimeGenerated": snap["generatedAtUtc"],
            "KpiName": name,
            "Status": status,
            "Unit": k.get("unit", ""),
            "Label": snap.get("label", ""),
            "SnapshotSha256": sha,
        }
        if status == "measured" and isinstance(k.get("value"), (int, float)) and not isinstance(k.get("value"), bool):
            row["Value"] = float(k["value"])
        rows.append(row)
    return rows


def token():
    out = subprocess.run(["az", "account", "get-access-token", "--resource", "https://monitor.azure.com",
                          "--query", "accessToken", "-o", "tsv"], capture_output=True, text=True, check=True)
    return out.stdout.strip()


def send(endpoint, dcr, rows, bearer):
    url = f"{endpoint.rstrip('/')}/dataCollectionRules/{dcr}/streams/{STREAM}?api-version={API_VERSION}"
    req = urllib.request.Request(url, data=json.dumps(rows).encode(), method="POST",
                                 headers={"Authorization": f"Bearer {bearer}", "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=30) as r:
        return r.status


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("snapshot")
    ap.add_argument("--endpoint")
    ap.add_argument("--dcr")
    ap.add_argument("--dry-run", action="store_true")
    a = ap.parse_args(argv)
    rows = rows_from_snapshot(a.snapshot)
    if a.dry_run:
        print(json.dumps(rows, indent=1))
        print(f"send_kpi_snapshot.py: {len(rows)} rows (dry run, nothing sent)", file=sys.stderr)
        return 0
    if not (a.endpoint and a.dcr):
        ap.error("--endpoint and --dcr are needed unless --dry-run")
    status = send(a.endpoint, a.dcr, rows, token())
    print(f"send_kpi_snapshot.py: {len(rows)} rows sent, HTTP {status}")
    return 0 if status == 204 else 1


if __name__ == "__main__":
    sys.exit(main())
