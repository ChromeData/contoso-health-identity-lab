"""Offline tests for prove_private_access.py (backlog chapter N02, ADR 0061).

No Azure, no network. They feed the verdict functions the shapes nslookup,
the service and `az vm run-command` return, including the wrong answers the
proof must catch. Run:
    python -m pytest lab/scripts/network/tests -q
"""

import importlib.util
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("ppa", HERE.parent / "prove_private_access.py")
ppa = importlib.util.module_from_spec(spec)
sys.modules["ppa"] = ppa
spec.loader.exec_module(ppa)

WINDOWS_NSLOOKUP = """Server:  UnKnown
Address:  192.168.1.1

Non-authoritative answer:
Name:    azkms-prod-eus2.vaultcore.azure.net
Address:  20.62.0.10
Aliases:  kv-idlab-7f3a.vault.azure.net
          kv-idlab-7f3a.privatelink.vaultcore.azure.net
"""

LINUX_NSLOOKUP = """Server:\t\t127.0.0.53
Address:\t127.0.0.53#53

Non-authoritative answer:
kv-idlab-7f3a.vault.azure.net\tcanonical name = kv-idlab-7f3a.privatelink.vaultcore.azure.net.
kv-idlab-7f3a.privatelink.vaultcore.azure.net\tcanonical name = data-prod-eus2.vaultcore.azure.net.
Name:\tdata-prod-eus2.vaultcore.azure.net
Address: 20.62.0.10
"""


class TestParseNslookup:
    def test_windows_output(self):
        aliases, addrs = ppa.parse_nslookup(WINDOWS_NSLOOKUP)
        assert "kv-idlab-7f3a.privatelink.vaultcore.azure.net" in aliases
        assert addrs == ["20.62.0.10"], "the DNS server's own address must not be counted"

    def test_linux_output(self):
        aliases, addrs = ppa.parse_nslookup(LINUX_NSLOOKUP)
        assert "kv-idlab-7f3a.privatelink.vaultcore.azure.net" in aliases
        assert addrs == ["20.62.0.10"]


class TestOutside:
    def test_public_address_behind_privatelink_cname_is_clean(self):
        assert ppa.outside_dns_verdict(["kv.privatelink.vaultcore.azure.net"], ["20.62.0.10"]) == []

    def test_no_privatelink_cname_is_a_finding(self):
        found = ppa.outside_dns_verdict(["kv.vault.azure.net"], ["20.62.0.10"])
        assert found and "privatelink" in found[0]

    def test_private_answer_on_the_outside_is_a_finding(self):
        # This PC resolving 10.42.1.5 means it is not really outside (VPN on).
        found = ppa.outside_dns_verdict(["kv.privatelink.vaultcore.azure.net"], ["10.42.1.5"])
        assert found and "not 'outside'" in found[0]

    def test_network_refusal_is_clean(self):
        body = '{"error":{"code":"Forbidden","message":"Public network access is disabled and request is not from a trusted service nor via an approved private link."}}'
        assert ppa.outside_http_verdict(403, body) == []

    def test_storage_authorization_failure_is_clean(self):
        body = "<Error><Code>AuthorizationFailure</Code><Message>This request is not authorized to perform this operation.</Message></Error>"
        assert ppa.outside_http_verdict(403, body) == []

    def test_401_means_public_access_is_on(self):
        # The wrong answer the proof exists to catch.
        found = ppa.outside_http_verdict(401, '{"error":{"code":"Unauthorized"}}')
        assert found and "public access is ON" in found[0]

    def test_no_connection_is_private_too(self):
        assert ppa.outside_http_verdict(None, "") == []


class TestInside:
    def test_private_address_and_tcp_is_clean(self):
        assert ppa.inside_verdict({"addresses": ["10.42.1.5"], "tcp443": True}) == []

    def test_public_answer_inside_means_zone_not_linked(self):
        found = ppa.inside_verdict({"addresses": ["20.62.0.10"], "tcp443": True})
        assert found and "not linked" in found[0]

    def test_no_tcp_is_a_finding(self):
        found = ppa.inside_verdict({"addresses": ["10.42.1.5"], "tcp443": False})
        assert found and "443" in found[0]

    def test_parse_run_command_single_address(self):
        # ConvertTo-Json writes a one-element array as a bare string.
        out = json.dumps({"value": [{"code": "ComponentStatus/StdOut/succeeded", "message": '{"addresses":"10.42.1.5","tcp443":true}'}]})
        assert ppa.parse_run_command(out) == {"addresses": ["10.42.1.5"], "tcp443": True}

    def test_command_refuses_a_name_that_could_inject(self):
        try:
            ppa.inside_command("kv.vault.azure.net'; Remove-Item C:\\ -Recurse; '", "rg", "vm")
        except ValueError:
            return
        raise AssertionError("a name with quotes must be refused before it reaches the VM")

    def test_command_is_run_powershell(self):
        cmd = ppa.inside_command("kv-idlab-7f3a.vault.azure.net", "rg-identity-lab", "vm-dc01")
        assert cmd[:4] == ["az", "vm", "run-command", "invoke"] and "RunPowerShellScript" in cmd
