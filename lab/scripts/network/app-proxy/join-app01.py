#!/usr/bin/env python3
"""join-app01.py - backlog chapter N03 (ADR 0062): steps 1 and 2 in one go.

  1. On DC01: 10-Prepare-App01-OnDc.ps1 (az vm run-command invoke, as
     SYSTEM): offline-join blob, Kerberos constrained delegation, WebServer
     enrol right. Its output carries the blob; this process keeps it in
     memory and never prints it.
  2. On APP01: 20-Install-App01.ps1 through lab/scripts/dc/run-on-dc.py
     --vm vm-app01, with the blob as a PROTECTED parameter (stdin:odj), so
     it is never on a command line, in Azure's run-command record, or on
     screen.

  python3 lab/scripts/network/app-proxy/join-app01.py --domain corp.contosohealthlab.com
  python3 lab/scripts/network/app-proxy/join-app01.py --domain ... --plan   # prints the plan only

APP01 joins OU=Servers,OU=Tier1 (made by chapter 11's Set-AdTiering.ps1), so
the tier GPO "Tier0 - Deny logon to Tier1 and Tier2" covers it: a Domain
Admin cannot sign in to it. --ou "" joins the default Computers container
instead (review 2, 2026-12-05).

Needs: az login with rights to run commands on both VMs (an owner-opened
write session, ADR 0030), DC01 and APP01 running. Python stdlib only.
"""
import argparse
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))


def tier1_servers_ou(domain):
    """corp.contosohealthlab.com -> OU=Servers,OU=Tier1,DC=corp,DC=contosohealthlab,DC=com"""
    labels = [x for x in domain.split(".") if x]
    if not labels or not all(x.replace("-", "").isalnum() for x in labels):
        raise ValueError(f"not a DNS domain name: {domain!r}")
    return "OU=Servers,OU=Tier1," + ",".join("DC=" + x for x in labels)


def prepare_command(rg, dc_vm, domain, ou=None):
    params = [f"DomainName={domain}"]
    if ou:
        params.append(f"OuDn={ou}")
    return [
        "az", "vm", "run-command", "invoke", "-g", rg, "-n", dc_vm,
        "--command-id", "RunPowerShellScript",
        "--scripts", "@" + os.path.join(HERE, "10-Prepare-App01-OnDc.ps1"),
        "--parameters", *params,
        "-o", "json",
    ]


def install_command(rg, app_vm, dc_ip):
    return [
        sys.executable, "-I", os.path.join(REPO, "lab", "scripts", "dc", "run-on-dc.py"),
        os.path.join(HERE, "20-Install-App01.ps1"),
        "--rg", rg, "--vm", app_vm,
        "--param", f"DcIp={dc_ip}",
        "--secret", "OdjBlob=stdin:odj",
    ]


def parse_prepare_output(az_json):
    """az run-command output -> (odj blob, kcd targets, enroll result)."""
    doc = json.loads(az_json)
    for v in doc.get("value", []):
        msg = (v.get("message") or "").strip()
        for line in msg.splitlines():
            line = line.strip()
            if line.startswith("{") and '"odj"' in line:
                d = json.loads(line)
                if not d.get("odj"):
                    raise ValueError("the DC returned no offline-join blob")
                return d["odj"], d.get("kcd", []), d.get("enroll", "")
    raise ValueError("no JSON result from 10-Prepare-App01-OnDc.ps1 (read its StdErr in the portal run-command history)")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--domain", required=True, help="AD DNS domain, e.g. corp.contosohealthlab.com")
    ap.add_argument("--rg", default="rg-identity-lab")
    ap.add_argument("--dc-vm", default="vm-dc01")
    ap.add_argument("--app-vm", default="vm-app01")
    ap.add_argument("--dc-ip", default="10.42.2.4")
    ap.add_argument("--ou", default=None, help='computer OU for APP01 (default: OU=Servers,OU=Tier1 of the domain; "" = the Computers container)')
    ap.add_argument("--plan", action="store_true", help="print the two commands, run nothing")
    a = ap.parse_args(argv)

    ou = tier1_servers_ou(a.domain) if a.ou is None else a.ou
    step1 = prepare_command(a.rg, a.dc_vm, a.domain, ou)
    step2 = install_command(a.rg, a.app_vm, a.dc_ip)
    if a.plan:
        print("step 1:", " ".join(step1))
        print("step 2:", " ".join(step2), "   (stdin: {\"odj\": <blob from step 1>})")
        return 0

    out = subprocess.run(step1, capture_output=True, text=True, timeout=900)
    if out.returncode != 0:
        # az's own error text names the VM and the command id, not the blob.
        print(out.stderr.strip()[-2000:], file=sys.stderr)
        return 1
    odj, kcd, enroll = parse_prepare_output(out.stdout)
    del out  # the only copy of the blob is now `odj`
    print(f"step 1 done on {a.dc_vm}: KCD to {', '.join(kcd)}; WebServer enrol right: {enroll}")

    p = subprocess.run(step2, input=json.dumps({"odj": odj}), text=True, timeout=3900)
    print(f"step 2 on {a.app_vm}: exit {p.returncode}")
    return p.returncode


if __name__ == "__main__":
    sys.exit(main())
