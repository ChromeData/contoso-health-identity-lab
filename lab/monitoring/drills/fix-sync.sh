#!/usr/bin/env bash
# drills/fix-sync.sh - the recovery: start the agent service on DC01, then let
# preflight.sh clear Cloud Sync's quarantine (its fix mode). As the operator.
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
"$here/../../scripts/operator/op" az vm run-command invoke -g rg-identity-lab -n vm-dc01 \
  --command-id RunPowerShellScript --scripts 'Start-Service AADConnectProvisioningAgent' >/dev/null
bash "$here/../../scripts/demo/preflight.sh"
