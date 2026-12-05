#!/usr/bin/env bash
# =============================================================================
# drills/probe.sh - the drill's HR change (C07, ADR 0086). Sends ONE worker,
# the drill account 499999 "Drill Probe", through Entra API-driven inbound
# provisioning with a new job title (the UTC time). Inbound provisioning
# writes it to AD at once; Cloud Sync must then carry it to Entra.
# Run as the lab operator. Needs: HR_SP and HR_JOB (the inbound app's service
# principal id and job id, as in preflight.sh) in the environment.
# The worker exists only for drills: create it once with the same command.
# =============================================================================
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
: "${HR_SP:?set HR_SP (inbound provisioning service principal id)}"
: "${HR_JOB:?set HR_JOB (inbound provisioning job id)}"
csv="$(mktemp --suffix=.csv)"
trap 'rm -f "$csv"' EXIT
stamp="$(date -u +%Y%m%dT%H%M%SZ)"
printf 'employeeId,givenName,surname,dept,jobTitle,manager,status,startDate,endDate\n499999,Drill,Probe,IT,probe %s,,joiner,2026-01-01,\n' "$stamp" >"$csv"
"$here/../../scripts/operator/op" pwsh -NoProfile -File "$here/../../scripts/mock-hr/Invoke-InboundProvisioning.ps1" \
  -ServicePrincipalId "$HR_SP" -JobId "$HR_JOB" -CsvPath "$csv" -UseAzureCliToken -HidePayload -Confirm:$false
echo "$stamp" >"${PROBE_STAMP_FILE:-$HOME/.pc3-drill-probe}"
echo "probe.sh: sent job title 'probe $stamp' for 499999"
