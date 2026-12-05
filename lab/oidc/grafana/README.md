# Grafana with Microsoft Entra ID (chapter 30, ADR 0045)

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Status: the container starts from these files and the sign-in configuration is accepted (`smoke.sh`, started on this PC on 2026-12-05, no tenant). Not run against Entra.

Grafana OSS 13.0.2 (pinned by digest) signs people in with Entra through OpenID Connect: authorization code with PKCE, a public client, no secret. The Entra app role in the ID token (Viewer, Editor, Admin) decides the Grafana role. The Entra side is `lab/terraform/modules/oidc-grafana`.

| File | What it is |
|---|---|
| `compose.yaml` | One container, `pa2-grafana`, on `127.0.0.1:26000` |
| `grafana.ini` | `[auth.azuread]`: client authentication none, PKCE, tenant-only, strict roles |
| `.env.example` | Copy to `.env` (git-ignored): tenant id, client id, a local break-glass admin |
| `smoke.sh` | Starts Grafana with placeholder ids, checks health, the login button and the redirect to Entra, then removes everything |

## Run (WSL)

```
cp .env.example .env        # fill in from terraform output grafana_settings
docker compose up -d
# open http://localhost:26000
docker compose down -v      # tear-down
```
