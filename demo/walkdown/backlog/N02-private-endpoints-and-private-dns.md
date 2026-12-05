# N02. Private access to platform services

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

DC day, at the end · 1 h · cost: one new private endpoint $0.01 an hour (**$7.30 a month if it stays**) + one DNS zone $0.50 a month; the vault's endpoint exists already. Under $0.05 for the session if the undo PR runs the same day.

## Ticket (open it first)

- **Summary:** N02: Key Vault and the evidence store reachable only through private endpoints; prove it inside and outside
- **Priority:** Medium
- **Request:** Turn public network access off on the vault and the evidence store. Add a private endpoint for the evidence store's blob service. Prove the names resolve privately inside the VNet and are refused outside.
- **Done when:** `prove_private_access.py` exits 0 for both names.

## Must already exist

Chapter 15 (evidence store). DC01 running (the inside view runs on it). An owner-opened operator write session for run command (ADR 0030). Do this at the END of a DC day, and not on a D03 or C02 day.

**What `operator_ip_ranges` controls.** Public access to the vault and the evidence store goes off only when `operator_ip_ranges` is empty. That value is not in `lab.tfvars`: it is the secret `tf-operator-ip-ranges` in the pipeline config vault, and it must never be committed (the repository is public). Emptying it also: takes your IP out of DC01's NSG rule and the Intune VM's NSG rule (both unused while there is no public IP), empties the Sentinel watchlist `operator_ips` (then `dc-logon-outside-operator-allowlist` treats every DC01 logon as outside the allowlist, its fail-safe), and closes D03's SSH rule and C02's SQL firewall. The PC loses data-plane access to the vault until the undo.

## Steps

1. [PC] Azure portal > Private endpoints. → `pe-kv-idlab-<suffix>`, connection state Approved. Say: this one already exists. **LIVE**
2. [PC, WSL] Empty the operator list in the pipeline config vault (stdin, nothing on a command line, nothing committed): `printf '%s' '[]' | lab/scripts/operator/set-pipeline-config.sh <pipeline config vault> tf-operator-ip-ranges`. Then the PR (runbook 19) with the flag only: `enable_net_private_endpoints = true` in `lab.tfvars`. → The plan adds `pe-evidence-blob`, zone `privatelink.blob.core.windows.net`, its links; vault and storage `public_network_access_enabled` change to false; the plan comment shows the NSG and watchlist changes as sensitive. **LIVE**
3. [PC] Azure portal > Storage accounts > `stidlabevidence<suffix>` > Networking. → Public network access: Disabled. Private endpoint connections: 1. **LIVE**
4. [PC, WSL] `python3 lab/scripts/network/prove_private_access.py --name kv-idlab-<suffix>.vault.azure.net`. → Outside: public IP behind `.privatelink.`, HTTP 403 network reason. Inside: 10.42.1.x, TCP 443 True. Exit 0. **LIVE**
5. [PC, WSL] The same for `stidlabevidence<suffix>.blob.core.windows.net`. → Exit 0. **LIVE**
6. [PC] Azure portal > Activity log. → The Run Command alert on DC01 fired twice. Say why. **LIVE**
7. [PC, WSL] The undo now (below), unless you keep the endpoint on purpose: it bills $0.01 an hour. **LIVE**

## Say this (in your own words)

- Inside the network the vault's name resolves to 10.42.1.x through the private zone; outside it resolves to a public address, and the vault refuses the network. (ADR 0061, `prove_private_access.py`)
- A 401 from outside would mean the public endpoint is open and only waits for a token; the proof fails on it. (ADR 0061)
- A private endpoint costs $0.01 an hour plus $0.01 per GB. (Azure retail price API, 2026-12-05)

## If it goes wrong

- Outside view shows a 10.42.1.x address: the PC uses the VPN (N05) or a hosts entry. Disconnect and run again.
- Inside view shows a public address: the zone is not linked to the lab VNet. Read Private DNS zones > the zone > Virtual network links.
- Terraform plan cannot read the vault after step 2: management-plane reads still work; a data-plane read means a resource needs the operator IP. Write your IP back to `tf-operator-ip-ranges` (Undo) and plan again.
- The plan comment shows an IP address: stop, close the PR. `operator_ip_ranges` must come from the vault only; check that `lab.tfvars` does not set it.

## Undo and stop billing

Write your IP back: `printf '%s' '["<your IP>/32"]' | lab/scripts/operator/set-pipeline-config.sh <pipeline config vault> tf-operator-ip-ranges`. Then PR: `enable_net_private_endpoints = false`. → The plan removes the endpoint and the zone and opens the vault and the store to your IP again; the watchlist has its row again. The vault's own endpoint stays (it is part of chapter 10). `terraform output net_billing_while_idle` does not list `pe-evidence-blob`.
