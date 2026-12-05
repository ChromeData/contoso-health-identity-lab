#!/usr/bin/env bash
# =============================================================================
# lab/scim-endpoint/smoke-test.sh - build and test the SCIM endpoint locally.
#
# Runs in WSL Ubuntu with Docker. Touches only containers and images named
# pd2-scim-*, and binds only 127.0.0.1 ports 24080 and 24081. Nothing leaves
# the machine except the image pulls (mcr.microsoft.com, github.com archive).
#
#   1. Builds the Release image (pd2-scim:release) and the Debug image
#      (pd2-scim:debug) from the same pinned source.
#   2. Debug container (127.0.0.1:24080): create, match, update, disable,
#      read back. Proves the SCIM logic that Entra provisioning calls.
#   3. Release container (127.0.0.1:24081): no token, a forged token and the
#      removed token issuer must all be refused. Proves the production branch
#      checks tokens.
#   4. Removes both containers. Keeps the images unless --clean.
#
# Usage: bash lab/scim-endpoint/smoke-test.sh [--clean]
# Exit 0 only if both phases pass.
# =============================================================================
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
clean=0
[ "${1:-}" = "--clean" ] && clean=1

dbg_name=pd2-scim-debug
rel_name=pd2-scim-release
cleanup() {
  docker rm -f "$dbg_name" "$rel_name" >/dev/null 2>&1 || true
  if [ "$clean" = 1 ]; then docker rmi pd2-scim:debug pd2-scim:release >/dev/null 2>&1 || true; fi
}
trap cleanup EXIT

# A throwaway HS256 key for the Debug container only (never stored).
key="$(head -c 48 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c 48)"

echo "== build Release"
docker build -q -t pd2-scim:release --build-arg CONFIGURATION=Release "$here" >/dev/null
echo "== build Debug (smoke test only)"
docker build -q -t pd2-scim:debug --build-arg CONFIGURATION=Debug "$here" >/dev/null

wait_up() {
  local port=$1 i
  for i in $(seq 1 60); do
    # Any HTTP answer (401 included) means Kestrel is listening.
    if curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:${port}/scim/Users" | grep -qE '^[1-5][0-9][0-9]$'; then
      return 0
    fi
    sleep 1
  done
  echo "container on port ${port} did not answer in 60 s" >&2
  return 1
}

echo "== Debug phase (127.0.0.1:24080)"
docker run -d --name "$dbg_name" -p 127.0.0.1:24080:8080 \
  -e ASPNETCORE_ENVIRONMENT=Development \
  -e Token__IssuerSigningKey="$key" \
  pd2-scim:debug >/dev/null
wait_up 24080
python3 -I "$here/smoke_client.py" --base http://127.0.0.1:24080 --mode debug --key "$key"

echo "== Release phase (127.0.0.1:24081)"
# Issuer and audience as the Entra provisioning service sends them for a
# non-gallery app (Learn, "Develop a SCIM endpoint", authorization section).
# The tenant id is a placeholder: no real token can match it.
docker run -d --name "$rel_name" -p 127.0.0.1:24081:8080 \
  -e Token__TokenIssuer="https://sts.windows.net/00000000-0000-0000-0000-000000000000/" \
  -e Token__TokenAudience="8adf8e6e-67b2-4cf2-a259-e3dc5476c621" \
  pd2-scim:release >/dev/null
wait_up 24081
python3 -I "$here/smoke_client.py" --base http://127.0.0.1:24081 --mode release

echo "SMOKE TEST PASS"
