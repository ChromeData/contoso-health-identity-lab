"""Offline tests for app-proxy/join-app01.py (backlog chapter N03, ADR 0062).

The offline-join blob is APP01's first machine password. These pin that it
travels only through stdin to a protected parameter, never through argv.
    python -m pytest lab/scripts/network/tests -q
"""

import importlib.util
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("join", HERE.parent / "app-proxy" / "join-app01.py")
join = importlib.util.module_from_spec(spec)
sys.modules["join"] = join
spec.loader.exec_module(join)


def az_output(message):
    return json.dumps({"value": [{"code": "ComponentStatus/StdOut/succeeded", "message": message},
                                 {"code": "ComponentStatus/StdErr/succeeded", "message": ""}]})


def test_parses_blob_and_delegation():
    msg = '{"odj":"QUJD","kcd":["HTTP/app01.corp.x","HTTP/app01"],"enroll":"granted"}'
    odj, kcd, enroll = join.parse_prepare_output(az_output(msg))
    assert odj == "QUJD" and kcd == ["HTTP/app01.corp.x", "HTTP/app01"] and enroll == "granted"


def test_empty_blob_is_refused():
    try:
        join.parse_prepare_output(az_output('{"odj":"","kcd":[]}'))
    except ValueError:
        return
    raise AssertionError("an empty blob must stop the run before APP01 is touched")


def test_no_json_is_refused():
    try:
        join.parse_prepare_output(az_output("djoin failed"))
    except ValueError:
        return
    raise AssertionError("output without the JSON line must stop the run")


def test_blob_never_on_a_command_line():
    cmd = join.install_command("rg-identity-lab", "vm-app01", "10.42.2.4")
    assert "OdjBlob=stdin:odj" in cmd, "the blob reaches run-on-dc.py as a protected parameter from stdin"
    assert not any("QUJD" in c for c in cmd)


def test_step_one_runs_on_the_dc_with_the_domain_only():
    cmd = join.prepare_command("rg-identity-lab", "vm-dc01", "corp.contosohealthlab.com")
    assert cmd[:4] == ["az", "vm", "run-command", "invoke"]
    assert "DomainName=corp.contosohealthlab.com" in cmd and "vm-dc01" in cmd


def test_app01_joins_the_tier1_servers_ou_by_default():
    # Review 2: in the default Computers container the tier GPO does not
    # cover APP01, so a Domain Admin could sign in to it.
    ou = join.tier1_servers_ou("corp.contosohealthlab.com")
    assert ou == "OU=Servers,OU=Tier1,DC=corp,DC=contosohealthlab,DC=com"
    cmd = join.prepare_command("rg-identity-lab", "vm-dc01", "corp.contosohealthlab.com", ou)
    assert "OuDn=" + ou in cmd and "DomainName=corp.contosohealthlab.com" in cmd


def test_empty_ou_means_the_computers_container():
    cmd = join.prepare_command("rg-identity-lab", "vm-dc01", "corp.contosohealthlab.com", "")
    assert not any(c.startswith("OuDn=") for c in cmd)


def test_a_bad_domain_is_refused():
    try:
        join.tier1_servers_ou("corp,DC=evil")
    except ValueError:
        return
    raise AssertionError("a domain with LDAP syntax in it must be refused")
