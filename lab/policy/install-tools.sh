#!/usr/bin/env bash
# =============================================================================
# lab/policy/install-tools.sh <dir> - install OPA and conftest into <dir>,
# pinned by version and by SHA-256 (linux amd64). Used by CI and by WSL.
# The hashes were read from each release's own checksum file on 2026-12-05
# and are written here, so a changed download fails instead of running.
# =============================================================================
set -euo pipefail
dest="${1:?usage: install-tools.sh <dir>}"
mkdir -p "$dest"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

OPA_VERSION="v1.23.0"
OPA_SHA256="5a3fe2aee94c370a5cdf59acca2101e2a48ae17d2cf911d45f0af6cdd3fe4e6a"
CONFTEST_VERSION="0.71.1"
CONFTEST_SHA256="c3f6b2a753bd56e377a1e51a95ae3e057f926f2e9139f7d5b5dfbbaf810f7985"

curl -fsSL -o "$tmp/opa" \
  "https://github.com/open-policy-agent/opa/releases/download/${OPA_VERSION}/opa_linux_amd64_static"
echo "${OPA_SHA256}  $tmp/opa" | sha256sum -c -

curl -fsSL -o "$tmp/conftest.tgz" \
  "https://github.com/open-policy-agent/conftest/releases/download/v${CONFTEST_VERSION}/conftest_${CONFTEST_VERSION}_Linux_x86_64.tar.gz"
echo "${CONFTEST_SHA256}  $tmp/conftest.tgz" | sha256sum -c -
tar -xzf "$tmp/conftest.tgz" -C "$tmp" conftest

install -m 0755 "$tmp/opa" "$tmp/conftest" "$dest/"
"$dest/opa" version | sed -n 1p   # not head: under pipefail head can end the pipe (SIGPIPE, exit 141)
"$dest/conftest" --version | sed -n 1p
