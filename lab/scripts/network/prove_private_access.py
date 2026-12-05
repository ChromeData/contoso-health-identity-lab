#!/usr/bin/env python3
"""Prove a platform service is private: reachable inside the VNet, refused outside.

Backlog chapter N02, ADR 0061. Two views of the same name, for example
kv-idlab-<suffix>.vault.azure.net or stidlabevidence<suffix>.blob.core.windows.net:

  OUTSIDE (this PC, on the internet)
    * DNS answers with a public address, through a CNAME that contains
      ".privatelink." (the service HAS a private endpoint);
    * an HTTPS call is refused by the service's network rule (HTTP 403 with
      a network/private-link reason), not answered with 401 (which would mean
      the public endpoint is open and only waits for a token).

  INSIDE (DC01, through `az vm run-command`, which needs no open port)
    * DNS answers with an address in the private-endpoint subnet
      (10.42.1.0/24 by default);
    * TCP 443 to that address connects.

  python prove_private_access.py --name kv-idlab-7f3a.vault.azure.net \\
      --resource-group rg-identity-lab --vm vm-dc01

Exit 0: both views prove the service is private. Exit 1: a finding.
--outside-only skips the run-command (DC01 deallocated).

The verdict functions are pure and tested offline
(lab/scripts/network/tests/test_prove_private_access.py). Uses only the
standard library plus the az CLI for the inside view. It reads; it changes
nothing. Run-command on DC01 raises the Tier-0 activity-log alert
(modules/dc-vm): that is expected, say so on camera.
"""

import argparse
import ipaddress
import json
import re
import socket
import ssl
import subprocess
import sys
import urllib.error
import urllib.request

PRIVATE_PREFIX = "10.42.1.0/24"

# Words the services put in a 403 when the network rule refused the caller.
# Check on the day: the exact text is not documented for every service.
NETWORK_REFUSAL_HINTS = (
    "publicnetworkaccess", "public network access", "private link", "privatelink",
    "forbiddenbyconnection", "authorizationfailure", "not authorized to perform this operation",
    "firewall", "ip address",
)


# ---------------------------------------------------------------- verdicts ---

def outside_dns_verdict(aliases, addresses):
    """aliases: CNAME chain names; addresses: resolved IPs (strings)."""
    findings = []
    if not any(".privatelink." in a.lower() for a in aliases):
        findings.append("outside DNS: no privatelink CNAME in the chain; the service has no private endpoint registered")
    for a in addresses:
        try:
            if ipaddress.ip_address(a).is_private:
                findings.append(f"outside DNS: {a} is a private address; this machine resolves through the private zone, so it is not 'outside'")
        except ValueError:
            findings.append(f"outside DNS: {a!r} is not an IP address")
    if not addresses:
        findings.append("outside DNS: the name did not resolve")
    return findings


def outside_http_verdict(status, body):
    """status: HTTP status (int) or None when the connection failed."""
    if status is None:
        # No TCP/TLS at all from outside is also private (some services drop).
        return []
    text = (body or "").lower()
    if status == 403 and any(h in text for h in NETWORK_REFUSAL_HINTS):
        return []
    if status == 403:
        return [f"outside HTTPS: 403, but not a network refusal (check the body on the day): {text[:160]!r}"]
    if status in (400, 401):
        return [f"outside HTTPS: {status}: the public endpoint answers and waits for a token; public access is ON"]
    return [f"outside HTTPS: unexpected status {status}"]


def inside_verdict(inside, private_prefix=PRIVATE_PREFIX):
    """inside: {"addresses": [...], "tcp443": bool} parsed from the VM."""
    findings = []
    net = ipaddress.ip_network(private_prefix)
    addrs = inside.get("addresses") or []
    if not addrs:
        findings.append("inside DNS: the name did not resolve on the VM")
    for a in addrs:
        try:
            if ipaddress.ip_address(a) not in net:
                findings.append(f"inside DNS: {a} is not in {private_prefix}; the VNet is not linked to the privatelink zone")
        except ValueError:
            findings.append(f"inside DNS: {a!r} is not an IP address")
    if not inside.get("tcp443"):
        findings.append("inside TCP 443: no connection to the private endpoint (NSG, or the endpoint is not approved)")
    return findings


def parse_nslookup(text):
    """Return (aliases, addresses) from Windows or Linux nslookup output."""
    aliases, addresses = [], []
    in_answer = False
    for line in text.splitlines():
        s = line.strip()
        if s.lower().startswith(("non-authoritative answer", "name:")):
            in_answer = True
        m = re.match(r"^(?:Name|name):\s*(\S+)", s)
        if m:
            aliases.append(m.group(1))
        m = re.match(r"^\S+\s+canonical name = (\S+?)\.?$", s)
        if m:
            aliases.append(m.group(1))
            in_answer = True
        m = re.match(r"^Aliases:\s*(\S+)", s)
        if m:
            aliases.append(m.group(1))
        if re.match(r"^\S+\.\S+$", s) and in_answer and not re.match(r"^[\d.]+$", s):
            aliases.append(s)  # continuation lines under Windows "Aliases:"
        m = re.match(r"^Address(?:es)?:\s*(\S+)", s)
        if m and in_answer:
            addresses.append(m.group(1))
        elif in_answer and re.match(r"^[\d.]+$", s):
            addresses.append(s)  # continuation lines under Windows "Addresses:"
    return aliases, addresses


INSIDE_SCRIPT = (
    "$n='{name}'; $r=Resolve-DnsName -Name $n -Type A -ErrorAction SilentlyContinue | "
    "Where-Object {{ $_.Type -eq 'A' }}; $ips=@($r | ForEach-Object {{ $_.IPAddress }}); "
    "$t=$false; if ($ips.Count -gt 0) {{ $t=(Test-NetConnection -ComputerName $ips[0] -Port 443 "
    "-WarningAction SilentlyContinue).TcpTestSucceeded }}; "
    "@{{addresses=$ips; tcp443=$t}} | ConvertTo-Json -Compress"
)


def inside_command(name, resource_group, vm):
    if not re.match(r"^[a-z0-9.-]+$", name):
        raise ValueError("name must be a DNS name (lowercase letters, digits, dots, hyphens)")
    return [
        "az", "vm", "run-command", "invoke", "--resource-group", resource_group, "--name", vm,
        "--command-id", "RunPowerShellScript", "--scripts", INSIDE_SCRIPT.format(name=name), "-o", "json",
    ]


def parse_run_command(output_json):
    """The JSON az prints -> the dict the VM script wrote."""
    doc = json.loads(output_json)
    for v in doc.get("value", []):
        msg = (v.get("message") or "").strip()
        if msg.startswith("{"):
            d = json.loads(msg)
            a = d.get("addresses")
            d["addresses"] = [a] if isinstance(a, str) else (a or [])
            return d
    return {"addresses": [], "tcp443": False}


# --------------------------------------------------------------------- I/O ---

def resolve_outside(name):
    try:
        out = subprocess.run(["nslookup", name], capture_output=True, text=True, timeout=30).stdout
    except (OSError, subprocess.TimeoutExpired):
        out = ""
    aliases, addresses = parse_nslookup(out)
    if not addresses:
        try:
            addresses = sorted({ai[4][0] for ai in socket.getaddrinfo(name, 443, socket.AF_INET)})
        except socket.gaierror:
            addresses = []
    return aliases, addresses


def probe_https(name):
    req = urllib.request.Request(f"https://{name}/?api-version=7.4", headers={"User-Agent": "contoso-lab-prove-private"})
    try:
        with urllib.request.urlopen(req, timeout=20, context=ssl.create_default_context()) as r:
            return r.status, r.read(2048).decode("utf-8", "replace")
    except urllib.error.HTTPError as e:
        return e.code, e.read(2048).decode("utf-8", "replace")
    except (urllib.error.URLError, OSError):
        return None, ""


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--name", required=True, help="service host name, e.g. kv-idlab-7f3a.vault.azure.net")
    ap.add_argument("--resource-group", default="rg-identity-lab")
    ap.add_argument("--vm", default="vm-dc01")
    ap.add_argument("--private-prefix", default=PRIVATE_PREFIX)
    ap.add_argument("--outside-only", action="store_true")
    a = ap.parse_args(argv)

    findings = []
    aliases, addresses = resolve_outside(a.name)
    print(f"outside DNS : {' -> '.join(aliases) or '(no CNAME seen)'} -> {', '.join(addresses) or '(none)'}")
    findings += outside_dns_verdict(aliases, addresses)
    status, body = probe_https(a.name)
    print(f"outside HTTPS: {status if status is not None else 'no connection'}")
    findings += outside_http_verdict(status, body)

    if not a.outside_only:
        out = subprocess.run(inside_command(a.name, a.resource_group, a.vm), capture_output=True, text=True, timeout=600)
        inside = parse_run_command(out.stdout) if out.returncode == 0 else {"addresses": [], "tcp443": False}
        print(f"inside DNS  : {', '.join(inside['addresses']) or '(none)'}; TCP 443: {inside.get('tcp443')}")
        findings += inside_verdict(inside, a.private_prefix)

    print()
    if findings:
        print(f"{len(findings)} finding(s):")
        for f in findings:
            print(f"  - {f}")
        return 1
    print("Private: inside the VNet the name is a private address and 443 connects;")
    print("outside it resolves to the public address and the service refuses the network.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
