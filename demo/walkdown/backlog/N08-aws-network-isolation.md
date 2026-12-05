# N08. The AWS side: network isolation

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

AWS day, with chapter 12 · 1 h · cost: **real money** (Paid plan, $0 credit): 4 interface endpoints at $0.01 an hour each and the t4g.micro, from chapter 12; this chapter's own resources are free. About $0.10 extra for 1 hour.

## Ticket (open it first)

- **Summary:** N08: Session Manager VPC with no way out, proved from the live VPC; the verifier fails on a hand-added internet route
- **Priority:** Medium
- **Request:** Show that the Session Manager server's subnet has no path to the internet, that the default security group is empty, and that a verifier that reads the live VPC catches a route someone adds by hand.
- **Done when:** the verifier exits 0, exits 1 after the hand-added route, and 0 again after it is removed; Session Manager still works.

## Must already exist

Chapter 12 (Session Manager applied, `enable_session_manager = true`, LabAdministrator session `aws sso login --profile idlab-admin`). Python 3 with boto3 in WSL.

## Steps

1. [PC, WSL] In `lab/terraform/aws`: set `enable_ssm_network_isolation = true`; targeted plan as in the README "Session Manager" step 2. → 4 to add (route table, association, default group, tag), nothing to change or destroy. **LIVE**
2. [PC, WSL] Apply. → `ssm_isolation_verify_command` output. **LIVE**
3. [PC, WSL] Run that command (`python3 lab/scripts/network/aws/prove_isolation.py --vpc-id <id> --require-endpoints ssm,ssmmessages,ec2messages,logs`). → OK lines; "Isolation verified"; exit 0. **LIVE**
4. [PC] Chapter 12 step 3: open a Session Manager shell. → Works: isolation did not cost the admin path. **LIVE**
5. [PC, WSL] The negative control. `aws ec2 create-internet-gateway`, `attach-internet-gateway` to the VPC, `create-route --route-table-id <private rt> --destination-cidr-block 0.0.0.0/0 --gateway-id <igw>`. Run step 3 again. → "has a route off the network, 0.0.0.0/0 to igw-..."; exit 1. **LIVE**
6. [PC, WSL] `delete-route`, `detach-internet-gateway`, `delete-internet-gateway`. Step 3 again. → exit 0. **LIVE**
7. [PC] AWS console > VPC > Your VPCs > `contoso-lab-ssm` > Resource map. → One subnet, one route table with only `local`, four endpoints, no gateway. **LIVE**

## Say this (in your own words)

- IAM says whether a principal may call an API; the route table says whether the host can reach the internet at all. They fail independently, so I check both. (ADR 0068; lab 12)
- AWS has no "private" flag on a subnet: it is private only because its route table has no way out, so the verifier reads the live routes, not the Terraform. (ADR 0068)
- On the first real run of this verifier, the open path was the VPC's default security group, which nobody had written in the Terraform. (lab 12 real-AWS run, 2026-08-12)

## If it goes wrong

- Step 1 shows changes to `session-manager.tf` resources: stop. This chapter only adds.
- The verifier reports a missing endpoint: chapter 12's endpoints were destroyed or are still creating. Do not "fix" it with a NAT gateway.
- Step 5 is refused: the LabAdministrator session expired (2 hours). Activate PIM again.

## Undo and stop billing

Step 6 first, always. Then `enable_ssm_network_isolation = false` and chapter 12's clean-up (`enable_session_manager = false`: "19 to destroy" plus this chapter's 4). AWS Billing the next day: no running endpoints.
