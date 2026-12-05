# C01. Kubernetes and identity: Entra groups, PIM for cluster admin, no stored secret

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Backlog · PATH A (kind) 1 h 30 min, $0 · PATH B (AKS) +1 h, about $0.25 · needs the M365 E5 trial (PIM)

## Ticket (open it first)

- **Summary:** C01: people reach Kubernetes through Entra groups; cluster admin only after a PIM activation
- **Priority:** Medium
- **Request:** Replace the impersonated groups of ADR 0010 with real Entra groups. Readers see one namespace. Cluster admin exists only while a PIM activation runs. Show it on kind (free); optionally on AKS.
- **Done when:** A reader's real Entra token lists pods in `clinical-apps` and is refused in `kube-system`; an admin is refused before activation and allowed after it.

## Must already exist

Day 1 done (`enable_premium`, the E5 trial running). Chapter 9 (PIM) understood. The `adm-` account that will be eligible. In WSL: `kind`, `kubectl`, Docker, and `kubelogin` (Azure/kubelogin release, SHA-256 checked). For PATH B: the $30 money guard set (RUN-PLAN).

## Steps

1. [PC] PR flow (P1 to P11 in [19](../19-change-access-with-code.md)), branch `kan-c01-k8s`: `enable_kind_entra_oidc = true`, `cloud_group_owner_object_ids` = your admin account, `k8s_reader_member_object_ids` = one test user, `k8s_eligible_admin_object_ids` = your `adm-` account. → The plan adds 2 groups, 1 PIM policy, 1 eligibility, 1 app, its service principal, 2 app role assignments. **LIVE**
2. [PC, WSL] `terraform -chdir=lab/terraform/envs/dev output -json cloud_backlog` → copy the four ids. **LIVE**
3. [PC, WSL] `TENANT_ID=.. CLIENT_ID=.. READERS_GROUP=.. ADMINS_GROUP=.. bash lab/k8s/entra-oidc/up.sh`, then `bash lab/k8s/entra-oidc/test-rbac.sh`. → "12 passed, 0 failed". **LIVE**
4. [PC] Entra admin center > Identity > Applications > Enterprise applications > `app-k8s-kind-pc3` > Users and groups. → Only the two groups. **LIVE**
5. [PC, WSL] As the test user: `kubectl --context pc3-entra-entra auth whoami`, then `get pods`, then `get pods -n kube-system`. Sign in with the device code. → `entra:<oid>` with group `entra:<readers id>`; the first list works; the second says Forbidden. **LIVE**
6. [PC, WSL] As the `adm-` account: `kubectl --context pc3-entra-entra get nodes`. → Forbidden. Entra admin center > Identity Governance > Privileged Identity Management > My roles > Groups > `PIM-K8s-Cluster-Admins` > Activate (reason + ticket number, 1 hour). Then `kubelogin remove-tokens` and `get nodes` again. → The node list. **LIVE**
7. [PC] Entra admin center > Groups > `PIM-K8s-Cluster-Admins` > Members. → No member outside the activation. **LIVE**
8. **PATH B (optional, bills):** PR `enable_aks = true`. Apply (about 6 minutes). `az aks get-credentials -g rg-identity-lab-aks -n aks-contoso-lab` as the reader, `kubectl get pods -n clinical-apps`. Then `az aks get-credentials ... --admin`. → Reader works; the admin kubeconfig is refused (local accounts off). Repeat step 6 against AKS. **LIVE**

## Say this (in your own words)

- I gave the cluster's admin right to a PIM group with no members. Admin exists only while someone has activated it, for at most 2 hours. (ADR 0080)
- The cluster trusts Entra's signed token, not a password; the user is the object id, so a renamed account keeps no stale access. (ADR 0080, `auth-config.yaml`)
- The workload side has no secret either: the pod's service-account token is exchanged for an Entra token. (ADR 0010, E-row of the 2026-11-07 run: 66/66)

## How long, what it costs

PATH A: 1 h 30 min, $0 (Docker on this PC). PATH B: about 1 hour more. AKS Free tier: no control-plane charge. While it exists it bills the node (`Standard_B2als_v2`, $0.0376 an hour), its OS disk (cents a day), the Standard load balancer of the outbound rule (verify: the Load Balancer price page showed no figure on 2026-12-05; about $0.025 an hour) and one public IP ($0.005 an hour). About $0.07 an hour; a 3-hour session about $0.25.

## If it goes wrong

- `kubectl` says "Unauthorized" with a valid sign-in: the token's audience is not the app's client id. Check `requested_access_token_version = 2` on the app, and that kubelogin uses `--server-id` = the client id.
- The reader has no group in `auth whoami`: the group claim needs `group_membership_claims`; a user in more than 200 groups gets no claim.
- Still Forbidden after activation: the old token is cached. `kubelogin remove-tokens`, then try again.
- AKS create fails on the node size: change `aks_node_vm_size` to `Standard_D2als_v6` ($0.0804 an hour), which the module allows.

## Undo and stop all billing

`bash lab/k8s/entra-oidc/down.sh` (kind gone). PATH B: PR `enable_aks = false`, apply, then Azure portal > Resource groups: `rg-identity-lab-aks` and the AKS node group `MC_rg-identity-lab-aks_*` are gone. PR `enable_kind_entra_oidc = false` removes the app and groups. Do it before the E5 trial ends: when PIM's licence ends, active time-bound memberships become permanent (Learn, licensing fundamentals).
