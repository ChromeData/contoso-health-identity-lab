# D05. Your own provisioning endpoint (SCIM)

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Backlog · 2 h 30 min · cost: $0 inside the Container Apps free grant, **if you delete it the same day**: the app keeps one replica running (`min_replicas = 1`, in-memory store), and the monthly free grant covers only about 8 days of it; after that it bills every hour · no DC01

## Ticket (open it first)

- **Summary:** D05: provision the shift-rota app through its own SCIM endpoint
- **Priority:** Medium
- **Request:** The in-house rota app has a SCIM 2.0 API. Connect it to Entra as a non-gallery app: mappings, matching rule, scoping to one group, and show a create, an update and a disable in the provisioning log.
- **Done when:** Three provisioning-log rows (create, update, disable) show "Success", and the endpoint shows the user inactive.

## Must already exist

Chapter 7 part 1 (enable_premium). A GitHub account for GitHub Container Registry. Docker in WSL.

## Steps

1. [PC, WSL] `bash lab/scim-endpoint/smoke-test.sh`. → "SMOKE TEST PASS". **LIVE**
2. [PC, WSL] Push the Release image: `docker tag pd2-scim:release ghcr.io/<you>/contoso-scim:d05`, `docker push`, make the package public on GitHub, copy its `sha256:` digest. **LIVE**
3. [PC] PR flow, branch `kan-d05-scim`. In `lab/terraform/envs/dev/lab.tfvars`: `enable_scim_endpoint = true` and `scim_image = "ghcr.io/<you>/contoso-scim@sha256:<digest>"` (a public image digest, not secret). The plan runs on GitHub, so a `TF_VAR_` set on the PC never reaches it. → The plan adds the Container App, "Contoso Health Rota (SCIM)", App-Rota-Users and a provisioning job (off). **LIVE**
4. [PC] Add two test users to App-Rota-Users. **LIVE**
5. [PC] Entra admin center > Enterprise apps > Contoso Health Rota (SCIM) > Provisioning > Admin credentials: the Tenant URL is set, Secret Token is empty > Test connection. → "The supplied credentials are authorized". **LIVE**
6. [PC] Provisioning > Mappings > Provision Microsoft Entra ID Users. → Matching: `userName` from `userPrincipalName` (precedence 1). `active` from `Switch([IsSoftDeleted], ...)` or `Not([IsSoftDeleted])`. Scope: "Sync only assigned users and groups". (check on the day) **LIVE**
7. [PC] Provision on demand > the first test user. → Create: Success. **LIVE**
8. [PC] Change the user's job title in Entra. Provision on demand again. → Update: Success (the title is sent). **LIVE**
9. [PC] Block sign-in for the user (Account enabled: off). Provision on demand. → Disable: `active false`, Success. **LIVE**
10. [PC] Monitoring > Provisioning logs: filter the app. → The three rows. **LIVE**

## Say this (in your own words)

- Entra must reach the endpoint from the internet, or through Microsoft's provisioning agent; I used Container Apps, free at this size. (ADR 0074)
- With Secret Token blank, Entra sends its own token, and my endpoint accepts only that issuer and audience; Microsoft calls this a testing mode. (Learn, "Develop a SCIM endpoint", read 2026-12-05)
- The matching rule decides "is this the same person?"; a wrong one makes duplicates. (Learn, attribute mappings)

## If it goes wrong

- Test connection 401: the tenant id in the app's issuer is wrong, or the image is a Debug build. Check the Container App's environment values.
- Test connection 404: the Tenant URL lacks `/scim`.
- Updates become creates: the container restarted (in-memory store). Keep one replica; run on demand again.
- "Quarantine": the endpoint failed too often. Fix it, then Provisioning > Restart provisioning.

## Undo

PR: `enable_scim_endpoint = false` and clear `scim_image` (deletes the Container App, its environment, the app and the group), the same day. Delete the GHCR package if you want. After the undo nothing bills; before it, the one replica runs all the time and bills once the month's free grant is used (about 8 days at 0.25 vCPU; check the Container Apps price page on the day).
