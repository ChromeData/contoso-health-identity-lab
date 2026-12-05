# ADR 0074: The lab's own SCIM provisioning endpoint

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** BUILT. `modules/scim-endpoint` (mocked tests 3/3), wired behind `enable_scim_endpoint`; `lab/scim-endpoint/smoke-test.sh` (create, match, update, disable, read-back in the Debug image; no token, a forged token and the removed token issuer refused in the Release image). The smoke test was reported to pass 10/10 on the owner's PC on 2026-12-05, but its output was not kept in the repository, so by rule 1 of the ADR README it is not counted as RAN (review 2, 2026-12-05). To claim RAN · harness: run it again and commit the output as `lab/scim-endpoint/findings/<date>-smoke-test.txt`. Never connected to Entra. Backlog chapter D05.
- **Date:** 2026-12-05
- **Scope:** Contoso Health lab scenario. Not a real employer.

## Context

The lab provisions to gallery apps (AWS, ServiceNow). An IAM engineer must
also onboard an in-house app: the hospital's shift-rota tool exposes SCIM,
and Entra provisions to it as a non-gallery app. That job shows the parts a
gallery app hides: the tenant URL, the token, attribute mappings, the
matching rule, scoping, and the provisioning log.

## Options considered

### The SCIM service

1. **Microsoft's SCIM reference code (chosen).** `AzureAD/SCIMReferenceCode`,
   MIT licence, active (last commit 2026-11-10). It targets netcoreapp3.1
   (out of support) and ships a "DO NOT USE IN PRODUCTION" warning and an
   anonymous token issuer. The Dockerfile pins one commit by SHA-256,
   retargets to .NET 8, deletes the token issuer, and removes the sample's
   auth-failure handler, which answered HTTP 200 to a bad token (found by
   the smoke test, fixed, re-tested). It stores users in memory.
2. **A full open-source IdM with SCIM (midPoint, Keycloak plugins).** Real,
   but much bigger than a target app needs.
3. **Write one.** Not a real product: the lab uses real products and real reference code, not home-made stand-ins.

### How Entra reaches it from the internet

| Way | Price (read 2026-12-05) | Safety | Verdict |
|---|---|---|---|
| **Azure Container Apps, Consumption** | first 180,000 vCPU-s, 360,000 GiB-s, 2 M requests a month free; then $0.000024 per vCPU-s active | managed TLS 1.2+, HTTPS only, the app validates Entra's token | **chosen** |
| Microsoft Entra provisioning agent (on-premises SCIM) | agent free; needs a Windows Server host (DC01: about $0.05-0.10/h + NAT gateway ~$1.10/day) | no inbound port at all | the right answer for a private network; costs DC01 hours here |
| A tunnel (Cloudflare Tunnel, ngrok) to the PC | free tiers exist | a third party in the path, an account, the PC must stay on | rejected: real hospital apps are not on a laptop |
| App Service B1 | about $0.018/h, bills while idle | fine | more cost, no gain |

## Decision

1. Image: `lab/scim-endpoint/Dockerfile`, Release build, pushed by the
   owner to a public registry (GitHub Container Registry, $0) and pinned by
   digest in `scim_image`. Terraform refuses a tag.
2. Hosting: one Container App, 0.25 vCPU / 0.5 GiB, exactly one replica
   (the store is in memory), HTTPS ingress, no logs unless a workspace is
   given.
3. Authentication: the Secret Token field stays BLANK, so Entra sends a
   token it issues itself (issuer `https://sts.windows.net/<tenant>/`,
   audience `8adf8e6e-67b2-4cf2-a259-e3dc5476c621`), and the endpoint
   validates exactly that. Nothing secret exists to store or rotate.
   Learn calls this token "primarily for testing"; production uses the
   OAuth 2.0 client credentials grant (limits below).
4. Entra: a non-gallery app from the custom-app template, one assigned
   group `App-Rota-Users` (scoping: assigned users and groups only), the
   provisioning job from the `scim` template, OFF until the mappings are
   checked. Matching: `userName` to `userPrincipalName` (the custom-app
   default; verify on the day). `active` maps from `Not([IsSoftDeleted])`
   so a disable in Entra sends `active false`.

## Consequences

- **Cost:** inside the Container Apps free grant for a session: $0. Nothing
  bills while idle except above the grant. GHCR public image: $0.
  *Amendment 2026-12-05 (review 2):* the app is never idle. It keeps one
  replica (`min_replicas = 1`, because the store is in memory), 0.25 vCPU
  and 0.5 GiB, so the monthly grant (180,000 vCPU-seconds, 360,000
  GiB-seconds) lasts about 8 days; after that it bills by the second. The
  runbook deletes it the same day. Its two values (`enable_scim_endpoint`,
  `scim_image`) go in `lab.tfvars` in the chapter's PR: the plan runs on
  GitHub, so a `TF_VAR_` on the PC never reaches it.
- **Testing token.** Microsoft says the blank-token mode is for testing.
  The lab accepts that for a demo. Production: OAuth client credentials
  (Learn: "Publishers can configure SCIM jobs using client credentials").
- **In-memory store.** A restart forgets every user; the next cycle then
  creates them again. Fine for one session; a real app has a database.
- **Public endpoint.** Anyone can reach the URL; only Entra's token for this
  tenant gets past 401 (proven locally for no token and a forged token).
  verify: an IP allow-list for the `AzureActiveDirectory` service tag ranges
  (Learn, "IP Ranges") as a second layer.
- **Licence:** app provisioning is covered by the E5 trial (Entra ID P1/P2).
  verify: the exact edition Learn lists for non-gallery provisioning.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| Container: create, update, disable, refusals | `smoke-test.sh` | 10/10 reported on 2026-12-05; no record kept, so fill after running again and commit the output |
| Entra: a create, an update and a disable, each with a provisioning-log row "Success" | Provisioning logs, `AADProvisioningLogs` | fill after running |
| Test connection with the real token | Provisioning > Test connection | fill after running |

## Revisit trigger

- The rota tool becomes a real product with its own SCIM: replace the
  reference code, keep the Entra side.

## Evidence

- `lab/scim-endpoint/` (Dockerfile, smoke test, README with the run result)
- `lab/terraform/modules/scim-endpoint/`, `lab/terraform/envs/dev/additions-iddepth.tf`
- Runbook: `demo/walkdown/backlog/D05-your-own-provisioning-endpoint.md`

## Sources (read 2026-12-05)

- https://github.com/AzureAD/SCIMReferenceCode (MIT; "DO NOT USE IN PRODUCTION"; commit d8f1232b, 2026-11-10)
- https://learn.microsoft.com/en-us/entra/identity/app-provisioning/use-scim-to-provision-users-and-groups (blank Secret Token, audience 8adf8e6e-..., TLS 1.2, IP ranges, agent option, client credentials; updated 2026-09-16)
- https://azure.microsoft.com/en-us/pricing/details/container-apps/ (free grant, management meter scope)
- https://prices.azure.com/api/retail/prices (Container Apps meters, eastus2)
