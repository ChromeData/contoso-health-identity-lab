#!/usr/bin/env bash
# drills/alert-fired.sh <alert rule id> - exit 0 when Azure Monitor has a FIRED
# alert of that rule started after the drill began (DRILL_STARTED_UTC, set by
# the runbook). Read-only, as the operator.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
rule="${1:?alert rule resource id}"
since="${DRILL_STARTED_UTC:?set DRILL_STARTED_UTC (ISO 8601)}"
sub="$(cut -d/ -f3 <<<"$rule")"
n="$("$here/../../scripts/operator/op" az rest --method GET \
  --url "https://management.azure.com/subscriptions/${sub}/providers/Microsoft.AlertsManagement/alerts?api-version=2019-05-05-preview&alertRule=${rule}&timeRange=1d" \
  --query "length(value[?properties.essentials.startDateTime >= '${since}'])" -o tsv 2>/dev/null)"
[[ "${n:-0}" -gt 0 ]]
