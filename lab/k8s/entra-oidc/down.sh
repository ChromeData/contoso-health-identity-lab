#!/usr/bin/env bash
# lab/k8s/entra-oidc/down.sh - remove the pc3-entra cluster, its kubeconfig
# entries and the rendered files. Nothing in Azure or Entra is touched.
set -uo pipefail
kind delete cluster --name pc3-entra
kubectl config delete-context pc3-entra-entra >/dev/null 2>&1 || true
kubectl config delete-user entra >/dev/null 2>&1 || true
rm -rf "${PC3_WORK:-$HOME/.pc3-entra}"
echo "down.sh: pc3-entra removed"
