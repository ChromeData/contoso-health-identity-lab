#!/usr/bin/env bash
# =============================================================================
# lab/policy/run.sh - the rules on the Terraform plan (ADR 0083, runbook C04).
#
#   lab/policy/run.sh                 unit tests + both fixtures (offline)
#   lab/policy/run.sh <plan.json>     also judge a real plan JSON
#
# 1. opa test: every rule has a plan it must refuse and one it must pass.
# 2. Positive control: conftest must PASS fixtures/plan-good.json and REFUSE
#    fixtures/plan-bad.json with exactly the 8 expected rule ids. A gate that
#    is not seen to fail today is not reported as a pass (ADR 0026).
# 3. With an argument: conftest on that plan. Exit 1 if any rule fails.
#
# Needs opa and conftest on PATH (pinned versions: README.md).
# =============================================================================
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
policy="$here/terraform"
data="$here/data"

command -v opa >/dev/null || { echo "run.sh: opa not found" >&2; exit 2; }
command -v conftest >/dev/null || { echo "run.sh: conftest not found" >&2; exit 2; }

echo "== opa test"
opa test "$policy" "$data" -v

echo "== positive control: the good plan passes"
conftest test --no-color --policy "$policy" --data "$data" "$here/fixtures/plan-good.json"

echo "== positive control: the bad plan is refused, one failure per rule"
set +e
out="$(conftest test --no-color --output json --policy "$policy" --data "$data" "$here/fixtures/plan-bad.json")"
rc=$?
set -e
if [[ $rc -eq 0 ]]; then
  echo "run.sh: FAIL - the bad plan passed. The gate missed it." >&2
  exit 1
fi
got="$(printf '%s' "$out" | python3 -I -c '
import json, sys
res = json.load(sys.stdin)
ids = sorted(f["msg"].split(" ", 1)[0] for r in res for f in (r.get("failures") or []))
print(" ".join(ids))
')"
want="BG1 BG2 PS1 PS2 PS3 SP1 SP2 SP3"
if [[ "$got" != "$want" ]]; then
  echo "run.sh: FAIL - expected rule ids [$want], got [$got]" >&2
  exit 1
fi
echo "refused as expected: $got"

if [[ $# -ge 1 ]]; then
  echo "== the plan under review: $1"
  conftest test --no-color --policy "$policy" --data "$data" "$1"
fi
echo "run.sh: PASS"
