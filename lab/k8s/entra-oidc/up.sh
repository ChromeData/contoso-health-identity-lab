#!/usr/bin/env bash
# =============================================================================
# lab/k8s/entra-oidc/up.sh - the kind cluster "pc3-entra" that trusts Entra
# sign-ins (C01, ADR 0080, PATH A). Free: it runs in Docker on this PC.
#
#   TENANT_ID=.. CLIENT_ID=.. READERS_GROUP=.. ADMINS_GROUP=.. up.sh
#
# The four values are the outputs of modules/kubernetes-entra-access
# (tenant_id, kind_api_client_id, readers_group_object_id,
# cluster_admins_group_object_id). They are identifiers, not secrets.
#
# Steps: render the three templates into a private folder, create the
# cluster, apply the RBAC, and add a kubeconfig user "entra" that signs in
# with kubelogin (device code). Nothing here signs in: kubectl asks you to
# sign in the first time you use the "entra" user.
# Remove everything: down.sh
# =============================================================================
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cluster="pc3-entra"
guid='^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'

for v in TENANT_ID CLIENT_ID READERS_GROUP ADMINS_GROUP; do
  val="${!v:-}"
  [[ "$val" =~ $guid ]] || { echo "up.sh: $v must be a GUID (got '${val}')" >&2; exit 2; }
done
for t in kind kubectl docker; do
  command -v "$t" >/dev/null || { echo "up.sh: $t not found" >&2; exit 2; }
done
if kind get clusters 2>/dev/null | grep -qx "$cluster"; then
  echo "up.sh: cluster $cluster exists already (down.sh removes it)" >&2
  exit 2
fi

# The rendered files live under $HOME, which the Docker daemon can see.
work="${PC3_WORK:-$HOME/.pc3-entra}"
mkdir -p "$work/auth"
chmod 700 "$work"
render() {
  sed -e "s/__TENANT_ID__/${TENANT_ID}/g" -e "s/__CLIENT_ID__/${CLIENT_ID}/g" \
      -e "s/__READERS_GROUP__/${READERS_GROUP}/g" -e "s/__ADMINS_GROUP__/${ADMINS_GROUP}/g" \
      -e "s#__AUTH_CONFIG_DIR__#${work}/auth#g" "$1"
}
render "$here/auth-config.yaml" >"$work/auth/auth-config.yaml"
render "$here/cluster.yaml" >"$work/cluster.yaml"
render "$here/rbac.yaml" >"$work/rbac.yaml"
if grep -q '__[A-Z_]*__' "$work"/auth/auth-config.yaml "$work"/cluster.yaml "$work"/rbac.yaml; then
  echo "up.sh: a placeholder was not replaced" >&2
  exit 1
fi

kind create cluster --config "$work/cluster.yaml" --wait 120s
ctx="kind-${cluster}"
kubectl --context "$ctx" apply -f "$work/rbac.yaml"

# The "entra" user: kubelogin gets an Entra token for the app (device code,
# so no browser window opens on its own). kubelogin is Azure/kubelogin.
kubectl config set-credentials entra \
  --exec-api-version=client.authentication.k8s.io/v1beta1 \
  --exec-command=kubelogin \
  --exec-arg=get-token \
  --exec-arg=--login --exec-arg=devicecode \
  --exec-arg=--tenant-id --exec-arg="$TENANT_ID" \
  --exec-arg=--client-id --exec-arg="$CLIENT_ID" \
  --exec-arg=--server-id --exec-arg="$CLIENT_ID" \
  --exec-interactive-mode=IfAvailable >/dev/null
kubectl config set-context "${cluster}-entra" --cluster="$ctx" --user=entra --namespace=clinical-apps >/dev/null

echo "up.sh: cluster $cluster is up on 127.0.0.1:25443"
echo "up.sh: admin (kind's own certificate): kubectl --context $ctx ..."
echo "up.sh: as an Entra user:               kubectl --context ${cluster}-entra get pods"
