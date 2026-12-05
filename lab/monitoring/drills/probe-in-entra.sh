#!/usr/bin/env bash
# drills/probe-in-entra.sh - exit 0 when the LAST probe's job title is visible
# on the Entra user (Cloud Sync carried it). Read-only Graph call as the operator.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
stamp="$(cat "${PROBE_STAMP_FILE:-$HOME/.pc3-drill-probe}" 2>/dev/null)" || exit 1
title="$("$here/../../scripts/operator/op" az rest --method GET \
  --url "https://graph.microsoft.com/v1.0/users?\$filter=employeeId eq '499999'&\$select=jobTitle" \
  --query 'value[0].jobTitle' -o tsv 2>/dev/null)"
[[ "$title" == "probe $stamp" ]]
