#!/usr/bin/env bash
# =============================================================================
# break-tests.sh - prove the networking backlog's tests can fail (ADR 0026:
# a check counts only after it has been seen to fail).
#
#   bash lab/scripts/network/break-tests.sh            # all breaks
#   TF=terraform-1.16.5 bash lab/scripts/network/break-tests.sh
#
# For each break: copy the module (or the aws root) to a scratch folder,
# change ONE thing that makes the design wrong, run `terraform test`, and
# require that it FAILS and that the named run is the one that failed. The
# substitution is checked first, so a typo in a break cannot pass for the
# wrong reason. Nothing here signs in or touches a cloud: mocked providers
# only. Pattern from the owner's archived lab 17 (scripts/break-tests.sh).
# =============================================================================
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../../terraform" && pwd)"
TF="${TF:-terraform}"
pass=0
fail=0

# break <name> <dir under lab/terraform> <file> <old text> <new text> <run that must fail>
brk() {
  local name="$1" dir="$2" file="$3" old="$4" new="$5" run="$6"
  local tmp
  tmp="$(mktemp -d)"
  cp -r "$ROOT/$dir/." "$tmp/"
  if ! OLD="$old" NEW="$new" python3 - "$tmp/$file" <<'PY'
import os, sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read().replace("\r\n", "\n")
old, new = os.environ["OLD"], os.environ["NEW"]
if s.count(old) != 1:
    sys.exit(f"substitution matched {s.count(old)} times, expected 1")
open(p, "w", encoding="utf-8").write(s.replace(old, new))
PY
  then
    echo "BROKEN BREAK  $name: the substitution did not match once"
    fail=$((fail + 1)); rm -rf "$tmp"; return
  fi
  local out
  out="$(cd "$tmp" && "$TF" init -backend=false -input=false >/dev/null 2>&1 && "$TF" test -no-color 2>&1)"
  if grep -q "run \"$run\"... fail" <<<"$out"; then
    echo "CAUGHT        $name -> run \"$run\" failed"
    pass=$((pass + 1))
  else
    echo "NOT CAUGHT    $name: run \"$run\" did not fail"
    grep -E "Success!|Failure!" <<<"$out" | tail -1
    fail=$((fail + 1))
  fi
  rm -rf "$tmp"
}

brk "snet-apps NSG loses its explicit inbound deny" \
  modules/net-hub main.tf \
  '"deny-all-in", priority = 4096, direction = "Inbound", access = "Deny"' \
  '"deny-all-in", priority = 4096, direction = "Inbound", access = "Allow"' \
  nsg_ends_in_explicit_deny_both_ways

brk "east-west route to Tier 0 removed" \
  modules/net-hub main.tf \
  'name                   = "tier0-via-firewall"
    address_prefix         = var.tier0_subnet_prefix' \
  'name                   = "tier0-via-firewall"
    address_prefix         = "192.0.2.0/24"' \
  firewall_basic_is_alert_only_and_needs_a_management_nic

brk "any wildcard FQDN accepted" \
  modules/net-hub variables.tf \
  '!strcontains(f, "*") || contains(var.approved_wildcard_fqdns, f)' \
  'true' \
  rejects_unapproved_wildcard_fqdn

brk "Basic firewall told to deny threats" \
  modules/net-hub main.tf \
  'var.firewall_sku_tier == "Basic" ? "Alert" : "Deny"' \
  '"Deny"' \
  firewall_basic_is_alert_only_and_needs_a_management_nic

brk "second copy of the vault DNS zone" \
  modules/net-private-endpoints main.tf \
  'created_zones = setsubtract(local.needed_zones, toset(var.existing_zone_names))' \
  'created_zones = local.needed_zones' \
  vault_reuses_the_keyvault_modules_zone

brk "VPN policy forgets break-glass" \
  modules/net-access-policies main.tf \
  'included_groups = var.ca072_group_object_ids
      excluded_groups = [var.break_glass_group_object_id]' \
  'included_groups = var.ca072_group_object_ids
      excluded_groups = []' \
  all_three_report_only_and_exclude_break_glass

brk "DC01 RDP allowed from anywhere" \
  modules/dc-vm main.tf \
  'source_address_prefix                      = var.bastion_subnet_prefix' \
  'source_address_prefix                      = "*"' \
  on_allows_bastion_then_denies_the_rest

brk "a route to the internet added by hand on AWS" \
  aws additions-net.tf \
  'tags   = { Name = "contoso-lab-ssm-private-rt", Tier = "private" }' \
  'tags   = { Name = "contoso-lab-ssm-private-rt", Tier = "private" }
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = "igw-0ccccccccccccccc"
  }' \
  private_subnet_has_no_way_out

brk "AWS default security group keeps an egress rule" \
  aws additions-net.tf \
  'tags   = { Name = "contoso-lab-ssm-default-locked" }' \
  'tags   = { Name = "contoso-lab-ssm-default-locked" }
  egress {
    protocol    = "-1"
    from_port   = 0
    to_port     = 0
    cidr_blocks = ["0.0.0.0/0"]
  }' \
  private_subnet_has_no_way_out

echo
echo "breaks caught: $pass, not caught or broken: $fail"
[ "$fail" -eq 0 ]
