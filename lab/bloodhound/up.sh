#!/usr/bin/env bash
# =============================================================================
# lab/bloodhound/up.sh - BloodHound Community Edition on the owner's PC (WSL).
#
#   bash lab/bloodhound/up.sh          start (first run: download + set up)
#   bash lab/bloodhound/up.sh down     stop and remove the containers (data kept)
#   bash lab/bloodhound/up.sh purge    stop and delete the containers AND data
#   bash lab/bloodhound/up.sh config   print the resolved compose file only
#
# Backlog D09 (ADR 0078): a DEFENSIVE review of the lab's own AD domain.
#
#   * SpecterOps' own docker-compose example, pinned to BloodHound CE v9.10.1
#     and checked by SHA-256 (Apache-2.0).
#   * Every port binds to 127.0.0.1 only. UI: http://127.0.0.1:8080/ui/login
#   * The two database passwords come from Windows Credential Manager
#     (contoso-lab-bhce-pg, contoso-lab-bhce-neo4j) through the lab's
#     keychain shim, into a mode-600 .env in ~/.contoso-bhce. Never in argv.
#   * The first start prints the generated admin password in the bloodhound
#     container log once ("Initial Password Set To"); store it as
#     contoso-lab-bhce-admin and change it at the first sign-in.
# =============================================================================
set -euo pipefail

BH_TAG="9.10.1"
COMPOSE_URL="https://raw.githubusercontent.com/SpecterOps/BloodHound/v${BH_TAG}/examples/docker-compose/docker-compose.yml"
COMPOSE_SHA256="6622888d5d94cee46f208d48e83bfcf01461651f79f41efa74049c005b7ec668"
STATE="${CONTOSO_BHCE_HOME:-$HOME/.contoso-bhce}"
PROJECT="contoso-bhce"
here="$(cd "$(dirname "$0")" && pwd)"
shim="$here/../scripts/demo/signin/keychain_shim.py"

secret() {
  # The lab's Credential Manager port of macOS `security` (keychain_shim.py).
  # CONTOSO_BHCE_FAKE_SECRETS=1 is for the offline config test only.
  if [ "${CONTOSO_BHCE_FAKE_SECRETS:-0}" = 1 ]; then echo "test-value-not-a-secret"; return 0; fi
  python3 -I "$shim" find-generic-password -s "$1" -w
}

fetch_compose() {
  mkdir -p "$STATE"
  chmod 700 "$STATE"
  if [ ! -f "$STATE/docker-compose.yml" ]; then
    curl -sSfL -o "$STATE/docker-compose.yml.tmp" "$COMPOSE_URL"
    echo "${COMPOSE_SHA256}  $STATE/docker-compose.yml.tmp" | sha256sum -c - >/dev/null
    mv "$STATE/docker-compose.yml.tmp" "$STATE/docker-compose.yml"
  fi
  echo "${COMPOSE_SHA256}  $STATE/docker-compose.yml" | sha256sum -c - >/dev/null
}

write_env() {
  local pg neo
  pg="$(secret contoso-lab-bhce-pg)" || { echo "contoso-lab-bhce-pg not in Credential Manager" >&2; exit 1; }
  neo="$(secret contoso-lab-bhce-neo4j)" || { echo "contoso-lab-bhce-neo4j not in Credential Manager" >&2; exit 1; }
  umask 077
  cat > "$STATE/.env" <<EOF
BLOODHOUND_TAG=${BH_TAG}
GRAPH_DRIVER=neo4j
POSTGRES_USER=bloodhound
POSTGRES_PASSWORD=${pg}
POSTGRES_DB=bloodhound
NEO4J_USER=neo4j
NEO4J_SECRET=${neo}
NEO4J_ALLOW_UPGRADE=true
BLOODHOUND_HOST=127.0.0.1
BLOODHOUND_PORT=8080
NEO4J_DB_PORT=7687
NEO4J_WEB_PORT=7474
EOF
}

dc() { docker compose -p "$PROJECT" --project-directory "$STATE" -f "$STATE/docker-compose.yml" "$@"; }

case "${1:-up}" in
  up)
    fetch_compose
    write_env
    dc up -d
    echo "BloodHound CE ${BH_TAG}: http://127.0.0.1:8080/ui/login"
    echo "First start only: docker logs ${PROJECT}-bloodhound-1 2>&1 | grep -i 'Initial Password'"
    ;;
  down)
    dc down
    ;;
  purge)
    dc down -v
    rm -f "$STATE/.env"
    ;;
  config)
    fetch_compose
    write_env
    dc config --quiet && echo "compose config: ok (pinned ${BH_TAG}, sha256 checked)"
    ;;
  *)
    echo "usage: $0 [up|down|purge|config]" >&2
    exit 2
    ;;
esac
