# lab/k8s/entra-oidc: people sign in to kind with Entra

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

The kind cluster `pc3-entra` trusts Microsoft Entra ID as its OIDC issuer (structured `AuthenticationConfiguration`). Two Entra groups get Kubernetes RBAC; the admin group is PIM-only. Decision: [ADR 0080](../../docs/adr/0080-kubernetes-human-access-through-entra-groups-and-pim.md). Runbook: [C01](../../../demo/walkdown/backlog/C01-kubernetes-and-identity.md). The Entra side: `modules/kubernetes-entra-access` (arrives with the Terraform pull request on Day 0).

```bash
TENANT_ID=.. CLIENT_ID=.. READERS_GROUP=.. ADMINS_GROUP=.. bash up.sh
READERS_GROUP=.. ADMINS_GROUP=.. bash test-rbac.sh     # 12 checks, no sign-in
bash down.sh
```

Loopback only, port 25443. The node image is the one ADR 0010 pins.

**Status:** RAN · harness on 2026-12-05 with synthetic ids: the API server loaded the file and called Entra's discovery (refused for the made-up tenant, as expected); 12 of 12 RBAC checks passed ([record](findings/2026-12-05-harness-run.txt)). A real Entra token: not yet.
