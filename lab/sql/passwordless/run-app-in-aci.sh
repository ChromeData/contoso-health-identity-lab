#!/usr/bin/env bash
# =============================================================================
# lab/sql/passwordless/run-app-in-aci.sh (C02, ADR 0081)
#   run-app-in-aci.sh <resource group> <app identity resource id> <identity client id> <server fqdn>
#
# Runs app/query.py ONCE inside Azure, in an Azure Container Instance that
# carries the user-assigned identity id-clinic-reports, prints its log, and
# deletes the container. The script travels as base64 in the command line,
# so no file is uploaded and no quoting can break it. Run as the operator.
# Cost: about $0.004 (1 vCPU, 1 GB, a few minutes).
# =============================================================================
set -euo pipefail
rg="${1:?resource group}"; mi="${2:?identity resource id}"; cid="${3:?identity client id}"; fqdn="${4:?server fqdn}"
here="$(cd "$(dirname "$0")" && pwd)"
b64="$(base64 -w0 "$here/app/query.py")"
name="aci-clinic-reports"
az container create -g "$rg" -n "$name" --image python:3.12-slim --os-type Linux \
  --assign-identity "$mi" --restart-policy Never --cpu 1 --memory 1 \
  --environment-variables SQL_SERVER="$fqdn" SQL_DATABASE=clinic-reports AZURE_CLIENT_ID="$cid" \
  --command-line "sh -c 'pip install -q mssql-python && echo $b64 | base64 -d > q.py && python q.py'" >/dev/null
for _ in $(seq 1 30); do
  state="$(az container show -g "$rg" -n "$name" --query 'containers[0].instanceView.currentState.state' -o tsv 2>/dev/null || true)"
  [[ "$state" == "Terminated" ]] && break
  sleep 10
done
az container logs -g "$rg" -n "$name"
az container delete -g "$rg" -n "$name" --yes >/dev/null
echo "run-app-in-aci.sh: container deleted"
