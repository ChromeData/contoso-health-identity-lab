# ADR 0068: AWS network isolation: the Session Manager VPC has no way out, and a verifier proves it from the live VPC

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** BUILT, tested with mocks (`lab/terraform/aws/additions-net.tf`, behind `enable_ssm_network_isolation`; `lab/scripts/network/aws/prove_isolation.py`, 26 offline tests). Not run on this lab's account. The verifier's design RAN on real AWS on 2026-08-12 in the owner's lab 12. Backlog chapter N08.
- **Date:** 2026-12-05
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.

## Context

The lab's AWS server path (ADR 0025, `aws/session-manager.tf`) already has a private subnet with no internet gateway and four interface endpoints for Session Manager. It ran once (E126).
Two gaps remain, both found by the owner's lab 12 on real AWS:

- The subnet has no explicit route table. It uses the VPC main route table. An internet route added to the main table later makes the "private" subnet public with no diff on any resource.
- The VPC's default security group is not managed. AWS creates it with all egress open; anything launched without a group lands in it.

IAM answers "may this principal call this API". It does not answer "can this host reach the internet". The two fail independently.

## Options considered

1. **Trust the Terraform.** The Terraform was correct in lab 12 too; the open path was in a group it did not declare.
2. **A second, separate isolated VPC** (lab 12 as it was). More resources, and it isolates nothing the lab uses.
3. **Harden the existing Session Manager VPC and verify the live VPC.** Free resources only; the verifier reads the deployed route graph.

## Decision

Option 3.

- An explicit private route table with **no route at all** (only AWS's implicit local route), associated with the subnet.
- `aws_default_security_group` with no rules.
- A `Tier=private` tag on the subnet (by `aws_ec2_tag`, so session-manager.tf is unchanged).
- The verifier (copied from lab 12 with a note of origin) reads the live VPC: no route off the network, explicit association, no public IP on launch, no 0.0.0.0/0 or CIDR ingress, no open egress, and (new) the four Session Manager interface endpoints present with private DNS. "Isolated" must never mean "unmanageable": a missing endpoint makes someone add a NAT gateway.
- The negative control is live: add `0.0.0.0/0` to an internet gateway on the private table by hand; the verifier must exit 1; remove it.

## Consequences

- Every AWS cost is real money (Paid plan, $0 credit). The hardening is free; the bill is Session Manager's: 4 interface endpoints at $0.01 an hour each and the t4g.micro. A 2-hour session is about $0.10 for the endpoints plus the instance. The negative control needs an internet gateway for minutes: an internet gateway has no hourly charge (check on the day on the VPC pricing page).
- The verifier needs boto3 and read-only EC2 Describe permissions (LabAdministrator or a read-only role).
- Not done: VPC flow logs on AWS (vended logs to CloudWatch, $0.50 per GB in us-east-1), and VPC Reachability Analyzer ($0.10 per analysis). Both are named in the runbook as the next step.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| Verifier on the live VPC | `prove_isolation.py --vpc-id ... --require-endpoints ssm,ssmmessages,ec2messages,logs` | exit 0 |
| Negative control | same command after a hand-added IGW route | exit 1 naming the route |
| Session Manager still works | Session Manager shell (chapter 12) | a logged session |

## Revisit trigger

A second VPC, a NAT gateway request, or Session Manager logging to S3.

## Evidence

- `lab/terraform/aws/tests/network_isolation.tftest.hcl` (3 runs); `lab/scripts/network/break-tests.sh` (2 AWS breaks: a hand-added internet route and a default-group egress rule, both caught).
- Origin: `PAM-Cloud-Labs-public/lab-12-network-isolation` (verifier, tests, real-AWS run of 2026-08-12) and `archive/lab-14-terraform-aws-secure-vpc`.

## Sources (read 2026-12-05)

- AWS PrivateLink pricing: interface endpoint "$0.01 per hour for each endpoint ENI" (us-east-1 example), $0.01 per GB processed. https://aws.amazon.com/privatelink/pricing/
- Amazon VPC pricing: gateway endpoints have no charge; Reachability Analyzer $0.10 per analysis. https://aws.amazon.com/vpc/pricing/
- Amazon CloudWatch pricing: vended logs to CloudWatch Logs $0.50 per GB (first tier). https://aws.amazon.com/cloudwatch/pricing/
