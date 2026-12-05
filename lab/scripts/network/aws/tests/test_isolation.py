"""Offline tests for the isolation verifier.

ORIGIN: copied from PAM-Cloud-Labs-public, lab-12-network-isolation/tests/
test_isolation.py (19 tests, 2026-12-02). TestSessionManagerEndpoints is new
for this lab (backlog chapter N08, ADR 0068). Run with no AWS account:
    python -m pytest lab/scripts/network/aws/tests -q

No AWS, no network. These feed the analyzer the exact shapes the EC2 API
returns and assert it reaches the right verdict.

The negative controls matter more than the positive ones. A verifier that
cannot fail is decoration, and this repo has been bitten by that enough times
to stop trusting a green result on sight.
"""

import importlib.util
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("prove", ROOT / "prove_isolation.py")
prove = importlib.util.module_from_spec(spec)
sys.modules["prove"] = prove
spec.loader.exec_module(prove)


def rt(routes, rt_id="rtb-1"):
    return {"RouteTableId": rt_id, "Routes": routes}


class TestInternetRoutes:
    def test_local_route_is_not_an_escape(self):
        # Every route table has this. It is VPC internal traffic.
        table = rt([{"DestinationCidrBlock": "10.20.0.0/16", "GatewayId": "local"}])
        assert prove.internet_routes(table) == []

    def test_igw_default_route_is_an_escape(self):
        table = rt([
            {"DestinationCidrBlock": "10.20.0.0/16", "GatewayId": "local"},
            {"DestinationCidrBlock": "0.0.0.0/0", "GatewayId": "igw-abc"},
        ])
        assert prove.internet_routes(table) == [("0.0.0.0/0", "igw-abc")]

    def test_nat_gateway_is_an_escape(self):
        # A NAT gateway is outbound only, which people treat as safe. It is
        # still a path off the network and still how data leaves.
        table = rt([{"DestinationCidrBlock": "0.0.0.0/0", "NatGatewayId": "nat-abc"}])
        assert prove.internet_routes(table) == [("0.0.0.0/0", "nat-abc")]

    def test_gateway_endpoint_is_NOT_an_escape(self):
        # The whole design depends on this being allowed. A vpce route reaches
        # an AWS service over the AWS network and cannot carry general traffic.
        table = rt([
            {"DestinationCidrBlock": "10.20.0.0/16", "GatewayId": "local"},
            {"DestinationPrefixListId": "pl-s3", "GatewayId": "vpce-abc"},
        ])
        assert prove.internet_routes(table) == []

    def test_igw_on_a_narrow_cidr_still_counts(self):
        # Someone routes one "harmless" range through the IGW. Still an escape.
        table = rt([{"DestinationCidrBlock": "1.2.3.0/24", "GatewayId": "igw-abc"}])
        assert prove.internet_routes(table) == [("1.2.3.0/24", "igw-abc")]

    def test_nat_instance_route_is_an_escape(self):
        # FAILS before 2026-12-02: a default route to a NAT instance carries
        # InstanceId and NetworkInterfaceId, fields the verifier never read.
        table = rt([{"DestinationCidrBlock": "0.0.0.0/0",
                     "InstanceId": "i-0abc", "NetworkInterfaceId": "eni-0abc"}])
        assert prove.internet_routes(table) == [("0.0.0.0/0", "i-0abc")]

    def test_eni_only_default_route_is_an_escape(self):
        table = rt([{"DestinationCidrBlock": "0.0.0.0/0", "NetworkInterfaceId": "eni-0abc"}])
        assert prove.internet_routes(table) == [("0.0.0.0/0", "eni-0abc")]

    def test_ipv6_default_route_counts(self):
        table = rt([{"DestinationIpv6CidrBlock": "::/0", "EgressOnlyInternetGatewayId": "eigw-1"}])
        assert prove.internet_routes(table) == [("::/0", "eigw-1")]


class TestTag:
    def test_reads_a_tag(self):
        assert prove.tag({"Tags": [{"Key": "Tier", "Value": "private"}]}, "Tier") == "private"

    def test_missing_tag_returns_default(self):
        assert prove.tag({"Tags": []}, "Tier", "none") == "none"

    def test_no_tags_key_at_all(self):
        assert prove.tag({}, "Tier", "none") == "none"


class TestRouteTableResolution:
    """The fallback to the main route table is the subtle bug this catches."""

    class FakeEC2:
        def __init__(self, tables):
            self._tables = tables

        def describe_route_tables(self, **_):
            return {"RouteTables": self._tables}

    def test_explicit_association_is_found(self):
        tables = [{
            "RouteTableId": "rtb-private",
            "Routes": [],
            "Associations": [{"SubnetId": "subnet-1"}],
        }]
        table, explicit = prove.route_table_for_subnet(self.FakeEC2(tables), "vpc-1", "subnet-1")
        assert table["RouteTableId"] == "rtb-private"
        assert explicit is True

    def test_unassociated_subnet_falls_back_to_main_and_is_flagged(self):
        # This is the real world failure: the subnet is named private, nobody
        # associated a route table, and the main table has an internet route.
        tables = [
            {"RouteTableId": "rtb-private", "Routes": [], "Associations": []},
            {
                "RouteTableId": "rtb-main",
                "Routes": [{"DestinationCidrBlock": "0.0.0.0/0", "GatewayId": "igw-abc"}],
                "Associations": [{"Main": True}],
            },
        ]
        table, explicit = prove.route_table_for_subnet(self.FakeEC2(tables), "vpc-1", "subnet-1")
        assert table["RouteTableId"] == "rtb-main"
        assert explicit is False, "must report that the association was implicit"
        assert prove.internet_routes(table), "and the main table leaks"


class TestSecurityGroups:
    class FakeEC2:
        def __init__(self, groups):
            self._groups = groups

        def describe_security_groups(self, **_):
            return {"SecurityGroups": self._groups}

    def test_group_referencing_another_group_is_clean(self):
        groups = [{
            "GroupId": "sg-data",
            "GroupName": "lab12-data",
            "IpPermissions": [{
                "FromPort": 5432, "ToPort": 5432, "IpProtocol": "tcp",
                "IpRanges": [], "Ipv6Ranges": [],
                "UserIdGroupPairs": [{"GroupId": "sg-app"}],
            }],
            "IpPermissionsEgress": [],
        }]
        assert prove.check_security_groups(self.FakeEC2(groups), "vpc-1") == []

    def test_open_ingress_is_caught(self):
        groups = [{
            "GroupId": "sg-app", "GroupName": "lab12-app",
            "IpPermissions": [{
                "FromPort": 22, "ToPort": 22, "IpProtocol": "tcp",
                "IpRanges": [{"CidrIp": "0.0.0.0/0"}],
                "Ipv6Ranges": [], "UserIdGroupPairs": [],
            }],
            "IpPermissionsEgress": [],
        }]
        found = prove.check_security_groups(self.FakeEC2(groups), "vpc-1")
        assert len(found) == 1
        assert "0.0.0.0/0" in found[0] and "22" in found[0]

    def test_unrestricted_egress_is_caught(self):
        # The AWS default. Almost always present, almost never questioned.
        groups = [{
            "GroupId": "sg-data", "GroupName": "lab12-data",
            "IpPermissions": [],
            "IpPermissionsEgress": [{
                "IpProtocol": "-1",
                "IpRanges": [{"CidrIp": "0.0.0.0/0"}],
                "Ipv6Ranges": [], "UserIdGroupPairs": [],
            }],
        }]
        found = prove.check_security_groups(self.FakeEC2(groups), "vpc-1")
        assert len(found) == 1
        assert "egress" in found[0].lower()

    def test_cidr_ingress_is_caught(self):
        # FAILS before 2026-12-02: only 0.0.0.0/0 was checked, although the
        # README and the Terraform output said CIDR rules were.
        groups = [{
            "GroupId": "sg-data", "GroupName": "lab12-data",
            "IpPermissions": [{
                "FromPort": 5432, "ToPort": 5432, "IpProtocol": "tcp",
                "IpRanges": [{"CidrIp": "10.20.2.0/24"}],
                "Ipv6Ranges": [], "UserIdGroupPairs": [],
            }],
            "IpPermissionsEgress": [],
        }]
        found = prove.check_security_groups(self.FakeEC2(groups), "vpc-1")
        assert len(found) == 1 and "10.20.2.0/24" in found[0]

    def test_ipv6_unrestricted_egress_is_caught(self):
        groups = [{
            "GroupId": "sg-app", "GroupName": "lab12-app", "IpPermissions": [],
            "IpPermissionsEgress": [{
                "IpProtocol": "-1", "IpRanges": [],
                "Ipv6Ranges": [{"CidrIpv6": "::/0"}], "UserIdGroupPairs": [],
            }],
        }]
        assert prove.check_security_groups(self.FakeEC2(groups), "vpc-1")

    def test_ipv6_open_ingress_is_caught(self):
        groups = [{
            "GroupId": "sg-app", "GroupName": "lab12-app",
            "IpPermissions": [{
                "IpProtocol": "-1", "IpRanges": [],
                "Ipv6Ranges": [{"CidrIpv6": "::/0"}], "UserIdGroupPairs": [],
            }],
            "IpPermissionsEgress": [],
        }]
        assert prove.check_security_groups(self.FakeEC2(groups), "vpc-1")


class TestSessionManagerEndpoints:
    """Isolated must not mean unmanageable (ADR 0068)."""

    REQUIRED = ["ssm", "ssmmessages", "ec2messages", "logs"]

    class FakeEC2:
        def __init__(self, endpoints):
            self._endpoints = endpoints

        def describe_vpc_endpoints(self, **_):
            return {"VpcEndpoints": self._endpoints}

    @staticmethod
    def ep(svc, private_dns=True, kind="Interface", state="available"):
        return {"ServiceName": f"com.amazonaws.us-east-1.{svc}", "VpcEndpointType": kind,
                "PrivateDnsEnabled": private_dns, "State": state}

    def test_all_four_present_is_clean(self):
        eps = [self.ep(s) for s in self.REQUIRED]
        assert prove.check_session_manager_endpoints(self.FakeEC2(eps), "vpc-1", self.REQUIRED) == []

    def test_missing_ssmmessages_is_caught(self):
        eps = [self.ep(s) for s in self.REQUIRED if s != "ssmmessages"]
        found = prove.check_session_manager_endpoints(self.FakeEC2(eps), "vpc-1", self.REQUIRED)
        assert len(found) == 1 and "ssmmessages" in found[0] and "missing" in found[0]

    def test_private_dns_off_is_caught(self):
        eps = [self.ep(s, private_dns=(s != "ssm")) for s in self.REQUIRED]
        found = prove.check_session_manager_endpoints(self.FakeEC2(eps), "vpc-1", self.REQUIRED)
        assert len(found) == 1 and "private DNS" in found[0]

    def test_gateway_type_for_ssm_is_caught(self):
        eps = [self.ep(s, kind=("Gateway" if s == "logs" else "Interface")) for s in self.REQUIRED]
        found = prove.check_session_manager_endpoints(self.FakeEC2(eps), "vpc-1", self.REQUIRED)
        assert len(found) == 1 and "expected Interface" in found[0]

    def test_not_required_means_not_checked(self):
        assert prove.check_session_manager_endpoints(self.FakeEC2([]), "vpc-1", []) == []

    def test_s3_gateway_endpoint_does_not_count_as_ssm(self):
        # A free S3 gateway endpoint is not a Systems Manager endpoint.
        eps = [self.ep("s3", kind="Gateway", private_dns=False)]
        found = prove.check_session_manager_endpoints(self.FakeEC2(eps), "vpc-1", ["ssm"])
        assert found and "ssm" in found[0]


class TestNoBoto3Needed:
    def test_module_imports_without_boto3(self):
        # The verifier must load (and its pure functions run) on a machine
        # with no AWS SDK: boto3 is imported only inside ec2_client().
        assert "boto3" not in prove.__dict__
