# ADR 0080: People reach Kubernetes through Entra groups; cluster admin is activated in PIM

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** RAN · harness (2026-12-05, PATH A only): the kind cluster `pc3-entra` started with the Entra `AuthenticationConfiguration`, the API server tried Entra's discovery document, and 12 of 12 RBAC checks passed with synthetic ids ([record](../../k8s/entra-oidc/findings/2026-12-05-harness-run.txt)). No Entra token was used. BUILT: `modules/kubernetes-entra-access` (8 mocked test runs pass), PATH B (AKS) never applied.
- **Date:** 2026-12-05
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Backlog chapter C01.
- **Extends:** [ADR 0010](0010-kubernetes-workload-identity-scope.md) (the workload half: one service account, no stored secret). ADR 0010 kept impersonated groups as a stand-in for people; this ADR replaces that stand-in with real Entra groups.

## Context

ADR 0010 proved that a pod reads one Key Vault secret with no stored credential. It left people out: the two "groups" in `lab/terraform/k8s/identity` are impersonated names, not Entra groups. An IAM engineer must show both halves: workloads with no secret, and people whose cluster access comes from the directory and whose admin access is temporary.

## Options considered

1. **AKS with Microsoft Entra integration and Azure RBAC for Kubernetes authorization.** The production pattern. Roles are Azure role assignments to groups, at cluster or namespace scope. Local accounts can be turned off. Bills while it exists.
2. **kind with kube-apiserver's structured authentication configuration (OIDC) trusting Entra.** Upstream Kubernetes; the API server checks Entra-signed tokens and maps the `groups` claim; Kubernetes RBAC binds the group object ids. Free, on the owner's PC.
3. **AKS with Entra sign-in and Kubernetes RBAC** (`admin_group_object_ids`, RoleBindings to group ids). Works, but the admin group binding is standing and outside Azure's audit of role assignments.
4. **Keep impersonated groups** (ADR 0010). No real identity provider in the loop.

## Decision

Build **options 1 and 2 side by side**, behind separate flags, with the **same two Entra groups**:

| Group | Kind | kind (PATH A) | AKS (PATH B) |
|---|---|---|---|
| `K8s-Clinical-Readers` | standing members | RoleBinding `view` in `clinical-apps` | Azure Kubernetes Service RBAC Reader at `.../namespaces/clinical-apps` |
| `PIM-K8s-Cluster-Admins` | PIM for Groups, **no standing member**, activation at most 2 hours, MFA + reason + ticket | ClusterRoleBinding `cluster-admin` | Azure Kubernetes Service RBAC Cluster Admin at cluster scope |

- **Identity is the `oid` claim**, prefixed `entra:`; groups are prefixed too, so no Entra value can pose as `system:masters` (checked in the harness).
- **kind trusts one tenant and one audience:** the issuer `https://login.microsoftonline.com/<tenant>/v2.0`, the app `app-k8s-kind-pc3` (v2 access tokens, groups claim, public client for kubelogin's device code, no secret), a `tid` rule, and a rule that refuses app-only tokens.
- **AKS:** Free tier, one `Standard_B2als_v2` node, `local_account_disabled = true`, Azure RBAC on, **no `admin_group_object_ids`** (that binding would be standing). The OIDC issuer and workload identity are on, and the `nightly-report` service account federates to a user-assigned identity: ADR 0010's trust, with the managed issuer in place of the storage-account website.
- Only the two groups can get a token for the kind app (`app_role_assignment_required`).

## Consequences

**Positive**
- The same groups and the same PIM activation drive two real Kubernetes authorizers. The video can show the activation turn "forbidden" into "allowed".
- PATH A costs nothing and runs on the PC; PATH B is the production form.

**Negative, said plainly**
- **A PIM activation reaches Kubernetes only with a new token.** The groups claim is fixed when the token is issued. After activation the admin must sign in again (`kubelogin remove-tokens`). After deactivation, an old token keeps the group until it expires (about 60 to 90 minutes for Entra access tokens; verify: the lifetime on the day). AKS with Azure RBAC checks group membership in Azure; whether it re-reads it per request is not confirmed (verify on the day).
- **kind is not AKS.** Claims are limited to upstream behaviour (`lab/docs/STAND-INS.md`).
- **Groups claim overage:** a user in more than 200 groups gets no groups claim in a JWT (Entra limit); the lab's users are in a handful.

**Risks and compensating controls**

| Risk | Control |
|---|---|
| A standing member is added to the admin group by hand | The group resource sets no members and no module adds one; the nightly drift check (ADR 0021) reads group members; C01 step 7 shows the empty member list. |
| The kind API server's port is reachable from the LAN | `apiServerAddress: 127.0.0.1`, fixed port 25443. |
| AKS left running | The runbook's undo deletes the resource group the same day; the $30 money rule applies (RUN-PLAN). |

## How it is measured

| Measure | Source | Target |
|---|---|---|
| RBAC matrix on kind (reader, admin, no group, other group, prefix) | `lab/k8s/entra-oidc/test-rbac.sh` | 12 of 12. Harness: 12 of 12 (2026-12-05). |
| A real Entra token: reader allowed in `clinical-apps`, refused in `kube-system` | C01 step 5, `kubectl auth whoami` | fill after running |
| Admin refused before activation, allowed after, with a new token | C01 step 6 | fill after running |
| AKS: `az aks get-credentials --admin` refused (local accounts off) | C01 PATH B step 3 | fill after running |

## Revisit trigger

- AKS becomes the lab's cluster: retire PATH A, point ADR 0010's `keyvault-trust` at the AKS issuer.
- Entra releases a way to put PIM activation state in a token without a new sign-in.

## Evidence

- `lab/terraform/modules/kubernetes-entra-access/` (module, 8 mocked runs)
- `lab/k8s/entra-oidc/` (`cluster.yaml`, `auth-config.yaml`, `rbac.yaml`, `up.sh`, `test-rbac.sh`, `down.sh`), and `findings/2026-12-05-harness-run.txt`
- Runbook `demo/walkdown/backlog/C01-kubernetes-and-identity.md`

## Sources (read 2026-12-05)

- Microsoft Learn, "Azure Kubernetes Service (AKS) Free, Standard, and Premium Pricing Tiers" (ms.date 2026-07-06): Free tier = "Free cluster management. Pay as you go for consumed resources", no financially backed SLA.
- Microsoft Learn, "Use Microsoft Entra ID Authorization for the Kubernetes API in AKS" (ms.date 2026-08-18): `--enable-azure-rbac`, the four built-in roles, namespace scope.
- Azure retail prices API, eastus2, 2026-12-05: AKS Standard tier $0.10 per cluster-hour; `Standard_B2als_v2` Linux $0.0376 an hour; Standard static public IP $0.005 an hour.
- Microsoft Learn, "Microsoft Entra ID Governance licensing fundamentals" (updated 2026-11-17): PIM for Groups needs Entra ID P2 or ID Governance for each eligible member; when a trial ends, eligible assignments are removed and time-bound active ones become permanent.
- Kubernetes documentation, "Authenticating" (structured authentication configuration). verify: the GA version line on the day; the harness shows 1.36.4 accepts `apiserver.config.k8s.io/v1`.
