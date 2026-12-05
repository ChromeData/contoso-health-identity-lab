#!/usr/bin/env bash
# =============================================================================
# lab/k8s/entra-oidc/test-rbac.sh - harness test of the pc3-entra cluster.
# Needs no Entra sign-in: it uses kind's admin certificate and Kubernetes
# impersonation (--as / --as-group) to ask the API server what each Entra
# identity may do, exactly as the RBAC objects grant it.
#
#   READERS_GROUP=.. ADMINS_GROUP=.. test-rbac.sh
#
# It checks:
#   1. kube-apiserver runs with --authentication-config and loaded our file
#      (the issuer URL is in the running config);
#   2. a reader may list pods in clinical-apps, nothing more;
#   3. a member of the PIM admin group is cluster-admin;
#   4. the same person with NO group (before the PIM activation) may do
#      nothing - the activation is what grants admin;
#   5. a user in an unrelated Entra group may do nothing;
#   6. an Entra group name cannot pose as system:masters (prefix).
# What it does NOT show: a real Entra token. That is C01 step 5, live.
# Exit 0 = every check as expected.
# =============================================================================
set -uo pipefail
ctx="kind-pc3-entra"
user="entra:cccccccc-0000-4000-8000-0000000000c1"
pass=0; fail=0
check() { # check <description> <expected yes|no> <kubectl auth can-i args...>
  local desc="$1" want="$2"; shift 2
  local got
  got="$(kubectl --context "$ctx" auth can-i "$@" 2>/dev/null || true)"
  if [[ "$got" == "$want" ]]; then pass=$((pass + 1)); echo "PASS  $desc ($got)"
  else fail=$((fail + 1)); echo "FAIL  $desc (want $want, got ${got:-error})"; fi
}

cp="pc3-entra-control-plane"
if docker exec "$cp" sh -c 'grep -q -- "--authentication-config=/etc/kubernetes/entra/auth-config.yaml" /etc/kubernetes/manifests/kube-apiserver.yaml'; then
  pass=$((pass + 1)); echo "PASS  kube-apiserver runs with --authentication-config"
else
  fail=$((fail + 1)); echo "FAIL  kube-apiserver has no --authentication-config"
fi
if docker exec "$cp" sh -c 'grep -q "login.microsoftonline.com/.*/v2.0" /etc/kubernetes/entra/auth-config.yaml'; then
  pass=$((pass + 1)); echo "PASS  the mounted file trusts the Entra v2.0 issuer"
else
  fail=$((fail + 1)); echo "FAIL  the mounted file does not name the Entra issuer"
fi
if kubectl --context "$ctx" get --raw /readyz >/dev/null 2>&1; then
  pass=$((pass + 1)); echo "PASS  the API server is ready with the file loaded"
else
  fail=$((fail + 1)); echo "FAIL  the API server is not ready"
fi

R="entra:${READERS_GROUP:?}"
A="entra:${ADMINS_GROUP:?}"
check "reader lists pods in clinical-apps"          yes list pods -n clinical-apps --as "$user" --as-group "$R"
check "reader reads a secret in clinical-apps"      no  get secrets -n clinical-apps --as "$user" --as-group "$R"
check "reader deletes a pod in clinical-apps"       no  delete pods -n clinical-apps --as "$user" --as-group "$R"
check "reader lists pods in kube-system"            no  list pods -n kube-system --as "$user" --as-group "$R"
check "activated admin deletes nodes"               yes delete nodes --as "$user" --as-group "$A"
check "activated admin reads secrets in kube-system" yes get secrets -n kube-system --as "$user" --as-group "$A"
check "same person before PIM activation, no group"  no  list pods -n clinical-apps --as "$user"
check "user in an unrelated Entra group"            no  list pods -n clinical-apps --as "$user" --as-group "entra:dddddddd-0000-4000-8000-0000000000d1"
check "Entra group named system:masters gets prefixed" no delete nodes --as "$user" --as-group "entra:system:masters"

echo "test-rbac.sh: ${pass} passed, ${fail} failed"
[[ $fail -eq 0 ]]
