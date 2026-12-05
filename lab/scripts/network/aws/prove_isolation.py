#!/usr/bin/env python3
"""Prove a subnet is actually isolated, by reading the live VPC.

ORIGIN: copied from the owner's PAM-Cloud-Labs-public repo,
lab-12-network-isolation/scripts/prove_isolation.py (run on real AWS on
2026-08-12, re-checked offline 2026-12-02). Changes for this lab (backlog
chapter N08, ADR 0068): boto3 is imported only when the script talks to
AWS, so the offline tests run without it; the subnet tag is a flag
(default Tier=private); a new check that the Session Manager interface
endpoints exist with private DNS, so "isolated" never means "unmanageable".

A Terraform file that says "private subnet" proves nothing. AWS has no private
flag on a subnet; a subnet is private only because its route table has no path
to an internet gateway. That is a property of the deployed graph, not of the
code, and the two drift apart constantly:

  - someone adds a 0.0.0.0/0 route to the "private" table for a one-off task
  - the explicit route table association is removed, so the subnet silently
    falls back to the VPC main table, which usually DOES have an internet route
  - a security group picks up an 0.0.0.0/0 ingress rule during an incident
  - a rule gets written against a CIDR block instead of a security group, so it
    grants access to whatever lands in that range later

Every one of those leaves the Terraform looking correct. So this reads the
actual VPC and answers the only question that matters: can anything in this
subnet reach the internet, and can anything unexpected reach the data tier.

  python prove_isolation.py --vpc-id vpc-0abc123
  python prove_isolation.py --vpc-id vpc-0abc123 --require-endpoints ssm,ssmmessages,ec2messages,logs

Exit 0 means isolated. Exit 1 means a real finding. Read-only: it calls
Describe* APIs only (ec2:DescribeRouteTables, DescribeSubnets,
DescribeSecurityGroups, DescribeVpcEndpoints).
"""

import argparse
import sys


def ec2_client(endpoint):
    import boto3  # only when talking to AWS: the offline tests need no boto3

    return boto3.client("ec2", endpoint_url=endpoint)


def tag(resource, key, default=""):
    for t in resource.get("Tags", []) or []:
        if t["Key"] == key:
            return t["Value"]
    return default


def route_table_for_subnet(ec2, vpc_id, subnet_id):
    """Return (route_table, is_explicit).

    The fallback matters. An unassociated subnet uses the VPC main route table,
    and reporting on the wrong table is how a subnet gets called private when
    it is not.
    """
    tables = ec2.describe_route_tables(
        Filters=[{"Name": "vpc-id", "Values": [vpc_id]}]
    )["RouteTables"]

    for rt in tables:
        for assoc in rt.get("Associations", []):
            if assoc.get("SubnetId") == subnet_id:
                return rt, True

    for rt in tables:
        for assoc in rt.get("Associations", []):
            if assoc.get("Main"):
                return rt, False

    return None, False


def internet_routes(route_table):
    """Routes that can carry traffic off the VPC.

    A gateway endpoint (vpce-) is not one of these. It reaches an AWS service
    over the AWS network and cannot carry general traffic, which is exactly why
    it is safe to attach to an isolated subnet.
    """
    escapes = []
    for r in route_table.get("Routes", []):
        dest = r.get("DestinationCidrBlock") or r.get("DestinationIpv6CidrBlock") or ""
        # Every target field the EC2 DescribeRouteTables Route shape has.
        # Until 2026-12-02 this read only five of them, so a default route to
        # a NAT instance (InstanceId / NetworkInterfaceId) had no target, was
        # skipped, and the subnet was reported isolated.
        target = (
            r.get("GatewayId")
            or r.get("NatGatewayId")
            or r.get("TransitGatewayId")
            or r.get("VpcPeeringConnectionId")
            or r.get("EgressOnlyInternetGatewayId")
            or r.get("InstanceId")
            or r.get("NetworkInterfaceId")
            or r.get("CarrierGatewayId")
            or r.get("LocalGatewayId")
            or r.get("CoreNetworkArn")
            or ""
        )
        if not target or target.startswith("vpce-"):
            continue
        if target == "local":
            continue
        if dest in ("0.0.0.0/0", "::/0"):
            escapes.append((dest, target))
        elif target.startswith(("igw-", "nat-", "eigw-")):
            escapes.append((dest, target))
    return escapes


def check_private_subnet(ec2, vpc_id, subnet):
    findings = []
    sid = subnet["SubnetId"]
    name = tag(subnet, "Name", sid)

    rt, explicit = route_table_for_subnet(ec2, vpc_id, sid)
    if rt is None:
        findings.append(f"{name}: no route table resolved at all")
        return findings

    if not explicit:
        findings.append(
            f"{name}: NOT explicitly associated with a route table, so it "
            f"inherits the VPC main table ({rt['RouteTableId']}). Anyone who "
            f"adds an internet route there makes this subnet public silently."
        )

    escapes = internet_routes(rt)
    for dest, target in escapes:
        findings.append(f"{name}: has a route off the network, {dest} to {target}")

    if subnet.get("MapPublicIpOnLaunch"):
        findings.append(f"{name}: assigns public IPs on launch")

    if not findings:
        print(f"  OK        {name}: no route off the network, table {rt['RouteTableId']}")
    return findings


def check_security_groups(ec2, vpc_id):
    findings = []
    groups = ec2.describe_security_groups(
        Filters=[{"Name": "vpc-id", "Values": [vpc_id]}]
    )["SecurityGroups"]

    for sg in groups:
        gname = sg.get("GroupName", sg["GroupId"])
        before = len(findings)

        # The default group is created by AWS and cannot be deleted. Flag it if
        # it is permissive rather than pretending it does not exist.
        for perm in sg.get("IpPermissions", []):
            port = perm.get("FromPort", "all")
            for rng in perm.get("IpRanges", []):
                cidr = rng.get("CidrIp")
                if cidr == "0.0.0.0/0":
                    findings.append(
                        f"{gname}: allows inbound from 0.0.0.0/0 on port {port}"
                    )
                elif cidr:
                    # The README always said the verifier fails a rule that
                    # grants by CIDR where it should reference a group; the
                    # code never checked it until 2026-12-02.
                    findings.append(
                        f"{gname}: allows inbound by CIDR {cidr} on port {port}; "
                        f"reference a security group instead"
                    )
            for rng in perm.get("Ipv6Ranges", []):
                cidr6 = rng.get("CidrIpv6")
                if cidr6 == "::/0":
                    findings.append(f"{gname}: allows inbound from ::/0")
                elif cidr6:
                    findings.append(f"{gname}: allows inbound by CIDR {cidr6}; reference a security group instead")

        # Unrestricted egress is the quiet one. It is the AWS default, so it is
        # almost always present, and it is the path a compromised host uses to
        # call home.
        for perm in sg.get("IpPermissionsEgress", []):
            for rng in perm.get("IpRanges", []):
                if rng.get("CidrIp") == "0.0.0.0/0":
                    findings.append(
                        f"{gname}: unrestricted egress to 0.0.0.0/0, a compromised "
                        f"host here can reach anything"
                    )
            for rng in perm.get("Ipv6Ranges", []):
                if rng.get("CidrIpv6") == "::/0":
                    findings.append(f"{gname}: unrestricted egress to ::/0")

        # Per group, not "no finding so far in any group": the earlier check
        # hid the OK line of every group after the first finding.
        if len(findings) == before:
            refs = sum(len(p.get("UserIdGroupPairs", [])) for p in sg.get("IpPermissions", []))
            if refs:
                print(f"  OK        {gname}: {refs} rule(s) reference a security group, not a CIDR")

    return findings


def check_session_manager_endpoints(ec2, vpc_id, required):
    """Isolation must not cost the admin path (ADR 0068).

    With no route off the VPC, the SSM Agent reaches Systems Manager only
    through interface endpoints with private DNS. A missing or broken one
    means no Session Manager shell, and someone "fixes" it by adding a NAT
    gateway: the exact route this verifier exists to catch.
    """
    findings = []
    if not required:
        return findings
    endpoints = ec2.describe_vpc_endpoints(
        Filters=[{"Name": "vpc-id", "Values": [vpc_id]}]
    )["VpcEndpoints"]
    by_service = {}
    for ep in endpoints:
        short = ep.get("ServiceName", "").rsplit(".", 1)[-1]
        by_service[short] = ep
    for svc in required:
        ep = by_service.get(svc)
        if ep is None:
            findings.append(f"endpoint {svc}: missing; the agent cannot reach Systems Manager without a route out")
            continue
        mine = []
        if ep.get("VpcEndpointType") != "Interface":
            mine.append(f"endpoint {svc}: type {ep.get('VpcEndpointType')}, expected Interface")
        if not ep.get("PrivateDnsEnabled"):
            mine.append(f"endpoint {svc}: private DNS is off; the agent would resolve the public address")
        state = (ep.get("State") or "").lower()
        if state and state != "available":
            mine.append(f"endpoint {svc}: state {state}")
        if not mine:
            print(f"  OK        endpoint {svc}: interface, private DNS, {state or 'state unknown'}")
        findings += mine
    return findings


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--vpc-id", required=True)
    ap.add_argument("--endpoint", default=None, help="e.g. http://localhost:4566")
    ap.add_argument("--tag", default="Tier=private", help="subnets to check, KEY=VALUE (default Tier=private)")
    ap.add_argument("--require-endpoints", default="",
                    help="comma list of interface endpoints that must exist, e.g. ssm,ssmmessages,ec2messages,logs")
    args = ap.parse_args()
    tag_key, _, tag_value = args.tag.partition("=")
    required = [x for x in args.require_endpoints.split(",") if x]

    ec2 = ec2_client(args.endpoint)

    subnets = ec2.describe_subnets(
        Filters=[{"Name": "vpc-id", "Values": [args.vpc_id]}]
    )["Subnets"]

    private = [s for s in subnets if tag(s, tag_key) == tag_value]
    if not private:
        print(f"no subnets tagged {tag_key}={tag_value} in this VPC")
        return 1

    print(f"Checking {len(private)} private subnet(s) and all security groups in {args.vpc_id}\n")

    findings = []
    for s in private:
        findings += check_private_subnet(ec2, args.vpc_id, s)
    findings += check_security_groups(ec2, args.vpc_id)
    findings += check_session_manager_endpoints(ec2, args.vpc_id, required)

    print()
    if findings:
        print(f"{len(findings)} isolation problem(s):")
        for f in findings:
            print(f"  - {f}")
        return 1

    print("Isolation verified. The private subnet has no path off the network,")
    print("and no security group is open to the internet.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
