#!/usr/bin/env bash
# =============================================================================
# lab/oidc/grafana/smoke.sh - start Grafana from THESE files with placeholder
# ids and prove the configuration is accepted, with no tenant:
#   * /api/health answers;
#   * the login page offers "Microsoft Entra ID";
#   * /login/azuread redirects to Entra's authorize endpoint for the tenant,
#     with the client id, PKCE (code_challenge, S256) and the localhost
#     redirect URI.
# Then it stops and removes the container and its volume. Run in WSL.
# =============================================================================
set -uo pipefail
cd "$(dirname "$0")"
TENANT=11111111-1111-1111-1111-111111111111
CLIENT=22222222-2222-2222-2222-222222222222
T="$(mktemp -d)"; trap 'docker compose --env-file "$T/env" -p pa2-grafana-smoke down -v >/dev/null 2>&1; rm -rf "$T"' EXIT
printf 'GF_AZ_TENANT_ID=%s\nGF_AZ_CLIENT_ID=%s\nGF_SECURITY_ADMIN_USER=pa2-breakglass\nGF_SECURITY_ADMIN_PASSWORD=%s\n' "$TENANT" "$CLIENT" "$(head -c 18 /dev/urandom | base64)" > "$T/env"
cp "$T/env" .env.smoke
sed 's#env_file: .env#env_file: .env.smoke#' compose.yaml > "$T/compose.yaml"
cp grafana.ini "$T/grafana.ini"
docker compose -f "$T/compose.yaml" --project-directory "$PWD" -p pa2-grafana-smoke up -d >/dev/null || { rm -f .env.smoke; echo "FAIL: compose up"; exit 1; }
rm -f .env.smoke
ok=1
for i in $(seq 1 60); do curl -fsS http://127.0.0.1:26000/api/health >/dev/null 2>&1 && break; sleep 2; done
H="$(curl -fsS http://127.0.0.1:26000/api/health)" && echo "health: $H" || { echo "FAIL: no health"; ok=0; }
curl -fsS http://127.0.0.1:26000/login | grep -q "Microsoft Entra ID" && echo "login page: offers Microsoft Entra ID" || { echo "FAIL: no Entra button"; ok=0; }
LOC="$(curl -sS -o /dev/null -w '%{redirect_url}' http://127.0.0.1:26000/login/azuread)"
for want in "https://login.microsoftonline.com/$TENANT/oauth2/v2.0/authorize" "client_id=$CLIENT" "code_challenge=" "code_challenge_method=S256" "redirect_uri=http%3A%2F%2Flocalhost%3A26000%2Flogin%2Fazuread" "scope=openid+email+profile"; do
  if grep -qF "$want" <<<"$LOC"; then echo "redirect has: $want"; else echo "FAIL: redirect lacks $want"; ok=0; fi
done
docker logs pa2-grafana 2>&1 | grep -iE "level=(error|crit)" | head -5
docker compose -f "$T/compose.yaml" --project-directory "$PWD" -p pa2-grafana-smoke down -v >/dev/null 2>&1
[ $ok = 1 ] && echo "SMOKE: PASS" || echo "SMOKE: FAIL"
[ $ok = 1 ]
