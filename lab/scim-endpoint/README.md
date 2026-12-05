# lab/scim-endpoint: the lab's own SCIM 2.0 target

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

The hospital's shift-rota app, as a SCIM 2.0 service that Entra provisions to as a non-gallery app.
It is Microsoft's SCIM reference code (`AzureAD/SCIMReferenceCode`, MIT licence), built by the [`Dockerfile`](Dockerfile).
Design: [ADR 0074](../docs/adr/0074-own-scim-endpoint.md). Runbook: [D05](../../demo/walkdown/backlog/D05-your-own-provisioning-endpoint.md). Hosting: `modules/scim-endpoint` (arrives with the Terraform pull request on Day 0).

## What the Dockerfile changes

Nothing from the upstream repository is committed. The build downloads one commit (`d8f1232b`), checks its SHA-256, then:

1. deletes `TokenController.cs` (an anonymous token issuer for the sample);
2. deletes the sample's `OnAuthenticationFailed` handler (it answered HTTP 200 to a bad token);
3. moves both projects from `netcoreapp3.1` (no patches since 2022-12) to .NET 8.

The image runs as the non-root `app` user on port 8080.

## Smoke test

```bash
bash lab/scim-endpoint/smoke-test.sh          # keep the images
bash lab/scim-endpoint/smoke-test.sh --clean  # remove them after
```

It runs in WSL Docker, touches only `pd2-scim-*` containers and images, and binds only `127.0.0.1:24080` and `:24081`.

| Phase | What it proves |
|---|---|
| Debug image | match (empty), create (201), match (1), update, disable, read-back inactive |
| Release image | no token: 401; a self-signed token with the right issuer and audience: 401; the deleted token issuer: 404 |

**Reported PASS, 10/10, on the owner's PC on 2026-12-05, but the output was not kept, so the status is BUILT (ADR 0074, review 2).** Run it again and save the output as `findings/<date>-smoke-test.txt` to claim RAN · harness. The first run found the HTTP 200 answer to a bad token; the Dockerfile fix was re-tested.
It does not prove that Entra's real token is accepted. That is D05 step 5 ("Test connection").

## Limits

- Users are stored in memory. One replica only; a restart forgets them.
- Microsoft says the sample is not for production. The lab uses it as a target app for a demo.
