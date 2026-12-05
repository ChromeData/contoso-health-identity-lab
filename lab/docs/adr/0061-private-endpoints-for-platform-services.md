# ADR 0061: Private endpoints and private DNS for the vault and the evidence store

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** BUILT, tested with mocks (`modules/net-private-endpoints`, `lab/scripts/network/prove_private_access.py`). Not run. The Key Vault's own private endpoint (`modules/keyvault`) RAN in the first run of the lab. Backlog chapter N02.
- **Date:** 2026-12-05 (amended 2026-12-05 after review 2: see the amendment below)
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.

## Context

The Key Vault already has a private endpoint in `snet-private-endpoints` and the zone `privatelink.vaultcore.azure.net`.
Its public endpoint is open to the operator's /32 because the operator has no workstation in the VNet (the "lab compromise" in `modules/keyvault`).
The WORM evidence store has a private endpoint option that the root never turns on.
So the lab says "private" but has never shown it: inside the network the name gives a private address, outside the service refuses the network.

## Options considered

1. **Service endpoints.** Free, but the service keeps its public address and the firewall rule names a subnet. No private IP, no DNS proof.
2. **Private endpoints + private DNS zones, public access off.** One private address per service, DNS that differs by where you ask. $0.01 an hour per endpoint.
3. **Leave the operator /32 open.** The current lab compromise. Fine for a lab, wrong to present as the design.

## Decision

Option 2.

- A generic module makes one endpoint per service and the zone it needs. It **reuses** the vault zone that `modules/keyvault` owns and never makes a second copy (a second zone with the same name splits DNS).
- The first new endpoint is the evidence store's blob service. The zones link to the lab VNet and to the hub, so a VPN client (N05) resolves the private address too.
- Public access is turned off on the services themselves by `operator_ip_ranges = []` for the session (both modules already read it). That value is the pipeline config vault secret `tf-operator-ip-ranges`, never a line in `lab.tfvars` (see the amendment).
- The proof is a script, not a screenshot: `prove_private_access.py` resolves the name from this PC and from DC01 (run command, no open port), and calls the service. Inside: 10.42.1.x and TCP 443 connects. Outside: a public address behind a `privatelink` CNAME, and HTTP 403 with a network reason. A 401 means the public endpoint is open: the script fails.

## Consequences

- With `operator_ip_ranges = []`, the operator PC can no longer read the vault's data plane. Terraform's management-plane reads still work. Scripts that read secrets from the PC stop until the range is put back. Do this chapter at the end of a DC day.
- Each endpoint bills while it exists: $0.01 an hour (about $7.30 a month) plus $0.01 per GB. The zone is $0.50 a month.
- The exact 403 text differs by service; the script accepts a list of known network-refusal phrases. Check on the day.
- Run command on DC01 raises the Tier-0 activity-log alert (`modules/dc-vm`). That is expected; say so.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| Vault and blob names resolve privately on DC01 | `prove_private_access.py` inside view | 10.42.1.x, TCP 443 true |
| Same names refused from the PC | outside view | public IP behind `.privatelink.`, HTTP 403 network reason |

## Amendment 2026-12-05: how the operator list is emptied, and what else it controls (review 2)

- **Never in a pull request.** `operator_ip_ranges` is `sensitive` and comes
  from the pipeline config vault (`tf-operator-ip-ranges`), so the public
  plan comment never shows it. The first runbook said to set it to `[]`
  and "put it back" in a PR: putting it back that way would commit the
  operator's home address to the public repository. Runbook N02 now writes
  `[]` to the vault secret with `lab/scripts/operator/set-pipeline-config.sh`
  (stdin only), then opens the PR with the flag only; the undo writes the
  address back the same way.
- **What else goes with it.** The same list feeds DC01's NSG rule, the
  Intune VM's NSG rule, the Sentinel watchlist `operator_ips` (read by
  `dc-logon-outside-operator-allowlist`, which then alerts on every DC01
  logon, its fail-safe), D03's SSH rule and C02's SQL firewall. So N02 runs
  at the end of a DC day, not on a D03 or C02 day, and its undo runs the
  same day.
- **Idle cost.** A forgotten endpoint is $7.30 a month plus $0.50 for its
  zone; the backlog README lists it with the other idle bills.

## Revisit trigger

A new platform service with data (for example a database), or a workstation inside the VNet that removes the need for the operator /32.

## Evidence

- `lab/terraform/modules/net-private-endpoints/tests/private_endpoints.tftest.hcl` (6 runs, 3 broken on purpose).
- `lab/scripts/network/tests/test_prove_private_access.py` (15 tests, including the 401 case that must fail).

## Sources (read 2026-12-05)

- Azure retail price API: "Virtual Network Private Link / Standard Private Endpoint" $0.01 per hour; "Standard Data Processed - Ingress/Egress" $0.01 per GB (first tier); Azure DNS private zone $0.50 per zone per month (first 25). The Private Link and DNS pricing pages show "$-" placeholders, so the API is the source.
- Learn, "Azure Private Endpoint private DNS zone values" (zone names used in the module).
