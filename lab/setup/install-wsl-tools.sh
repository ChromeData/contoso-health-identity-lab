#!/usr/bin/env bash
# =============================================================================
# install-wsl-tools.sh - the tools the lab's bootstrap and tests call, in WSL
# Ubuntu on the Windows PC, pinned, with no sudo (everything in ~/.local).
# -----------------------------------------------------------------------------
#   lab/setup/install-wsl-tools.sh            install what is missing or at a
#                                             different version, then record
#   lab/setup/install-wsl-tools.sh --check    change nothing; print each tool
#                                             and exit 1 if one is not pinned
#
# Each download is checked against a SHA-256 before it is unpacked. Source of
# each hash: the vendor's own checksum file (Terraform SHA256SUMS, gh
# checksums.txt, Node SHASUMS256.txt, the PowerShell release asset digest).
# The Session Manager plugin, the AWS CLI zip and pip's zipapp have no published SHA-256:
# their hash below was taken at the first download on 2026-12-03 (trust on
# first use), so a changed file stops the install.
# Python packages (azure-cli) and PowerShell modules come from PyPI and the
# PowerShell Gallery at exact versions, without a hash.
# Nothing here signs in anywhere.
# =============================================================================
set -euo pipefail

TF_VERSION=1.16.5                 # the pipeline's version (.github/workflows/*.yml)
TF_SHA=2bc2fcfff033265c9e02ca0351f01794eb122f62a9b2a49a3294b9e49eaab5e4
GH_VERSION=2.103.3
GH_SHA=4c806978ffce1cec70853302a56d70ac6da4f19bae7adca4e1a8ab00633dd91d
AZ_VERSION=2.91.0                 # the version the lab's Mac used (mac-report 2026-12-03)
PIP_VERSION=25.3                  # pip's zipapp, only to fill the azure-cli venv
PIP_SHA=e6f15b8635aae29aa2aa3d5c0e5b19d8998f8012664ce091d79ef2ef0d6b25e9   # first download, 2026-12-03
AWS_VERSION=2.36.24
AWS_SHA=18a0807c25cb5b1737c652c554ab40404f6928dac677e1e263bbc19e16acd2fa   # first download, 2026-12-03
SSM_VERSION=1.2.896.0
SSM_SHA=53f51fcc67314a4bf85888a38a3967cd41f8d0f28a60a9469a63acf935ba713e
PWSH_VERSION=7.7.0                # same as PowerShell 7 on the Windows side
PWSH_SHA=c89d9c682d2c403dfe726f3df948e359675235a5bd6fab535776de69729ca0cb
NODE_VERSION=24.22.0
NODE_SHA=cc2f601cee82d9a5a233302fe307abc600727035fd7d2c3a3571755989e95008
TFDOCS_VERSION=0.25.1             # lab-tests.yml pins the same file and hash (module READMEs)
TFDOCS_SHA=246f1a3211c9dbbed4c4af82b856dbd40acda78816ac8cdb5203c2869b659c76
GRAPH_VERSION=2.41.2              # lab-tests.yml pins
PESTER_VERSION=5.7.1
PSSA_VERSION=1.25.0
GRAPH_MODULES="Microsoft.Graph.Authentication Microsoft.Graph.Users Microsoft.Graph.Users.Actions Microsoft.Graph.Groups Microsoft.Graph.Identity.Governance Microsoft.Graph.Identity.DirectoryManagement Microsoft.Graph.Applications Microsoft.Graph.Identity.SignIns Microsoft.Graph.Reports"

BIN="$HOME/.local/bin"; OPT="$HOME/.local/opt"; REC="$HOME/.local/share/contoso-lab/tools.txt"
CHECK=0; [ "${1:-}" = "--check" ] && CHECK=1
mkdir -p "$BIN" "$OPT" "$(dirname "$REC")"
case ":$PATH:" in *":$BIN:"*) ;; *) export PATH="$BIN:$PATH" ;; esac
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
FAIL=0

say()  { printf '%-26s %s\n' "$1" "$2"; }
get()  { curl -fsSL --retry 3 -o "$TMP/$2" "$1"; }
sha()  { local got; got="$(sha256sum "$TMP/$1" | cut -c1-64)"
         [ "$got" = "$2" ] || { echo "SHA-256 mismatch for $1: got $got, want $2" >&2; exit 3; }; }
have() { [ "$CHECK" = 1 ] && { say "$1" "${2:-MISSING (want $3)}"; [ "${2:-}" = "$3" ] || FAIL=1; return 0; }; [ "${2:-}" = "$3" ]; }

v_tf()   { "$BIN/terraform-$TF_VERSION" version 2>/dev/null | head -1 | sed -E 's/^Terraform v//'; }
v_gh()   { "$BIN/gh" --version 2>/dev/null | head -1 | awk '{print $3}'; }
v_az()   { "$BIN/az" version --query '"azure-cli"' -o tsv 2>/dev/null; }
v_aws()  { "$BIN/aws" --version 2>/dev/null | sed -E 's#^aws-cli/([^ ]+).*#\1#'; }
v_ssm()  { "$BIN/session-manager-plugin" --version 2>/dev/null; }
v_pwsh() { "$BIN/pwsh" -NoProfile -NoLogo -Command '$PSVersionTable.PSVersion.ToString()' 2>/dev/null; }
v_node() { "$BIN/node" --version 2>/dev/null | sed 's/^v//'; }
v_tfdocs() { "$BIN/terraform-docs" --version 2>/dev/null | head -1 | sed -E 's/^terraform-docs version v?([0-9.]+).*/\1/'; }
v_mod()  { "$BIN/pwsh" -NoProfile -NoLogo -Command "(Get-Module -ListAvailable $1 | Where-Object Version -eq '$2' | Select-Object -First 1).Version.ToString()" 2>/dev/null; }

# Terraform: a versioned file, never "terraform" on PATH, so an old one in
# ~/.local/bin is not used by mistake. The scripts read TERRAFORM_BIN.
if ! have terraform "$(v_tf)" "$TF_VERSION"; then
  get "https://releases.hashicorp.com/terraform/$TF_VERSION/terraform_${TF_VERSION}_linux_amd64.zip" tf.zip; sha tf.zip "$TF_SHA"
  unzip -q -o "$TMP/tf.zip" terraform -d "$TMP" && install -m 0755 "$TMP/terraform" "$BIN/terraform-$TF_VERSION"
fi

if ! have gh "$(v_gh)" "$GH_VERSION"; then
  get "https://github.com/cli/cli/releases/download/v$GH_VERSION/gh_${GH_VERSION}_linux_amd64.tar.gz" gh.tgz; sha gh.tgz "$GH_SHA"
  rm -rf "$OPT/gh" && mkdir -p "$OPT/gh" && tar -xzf "$TMP/gh.tgz" -C "$OPT/gh" --strip-components=1
  ln -sf "$OPT/gh/bin/gh" "$BIN/gh"
fi

if ! have az "$(v_az)" "$AZ_VERSION"; then
  # Ubuntu's python3 has no ensurepip without the python3-venv package (needs
  # sudo), so the venv is made without pip and pip's own zipapp installs into it.
  get "https://bootstrap.pypa.io/pip/zipapp/pip-$PIP_VERSION.pyz" pip.pyz; sha pip.pyz "$PIP_SHA"
  rm -rf "$OPT/azure-cli" && python3 -m venv --without-pip "$OPT/azure-cli"
  python3 "$TMP/pip.pyz" --python "$OPT/azure-cli/bin/python" install -q --disable-pip-version-check "azure-cli==$AZ_VERSION"
  ln -sf "$OPT/azure-cli/bin/az" "$BIN/az"
fi

aws_cli() {
  get "https://awscli.amazonaws.com/awscli-exe-linux-x86_64-$AWS_VERSION.zip" aws.zip
  sha aws.zip "$AWS_SHA"
  unzip -q -o "$TMP/aws.zip" -d "$TMP" && "$TMP/aws/install" -i "$HOME/.local/aws-cli" -b "$BIN" --update >/dev/null
}
if ! have aws "$(v_aws)" "$AWS_VERSION"; then aws_cli; fi

if ! have session-manager-plugin "$(v_ssm)" "$SSM_VERSION"; then
  get "https://s3.amazonaws.com/session-manager-downloads/plugin/$SSM_VERSION/ubuntu_64bit/session-manager-plugin.deb" ssm.deb; sha ssm.deb "$SSM_SHA"
  rm -rf "$OPT/ssm" && mkdir -p "$OPT/ssm" && dpkg-deb -x "$TMP/ssm.deb" "$OPT/ssm"
  ln -sf "$OPT/ssm/usr/local/sessionmanagerplugin/bin/session-manager-plugin" "$BIN/session-manager-plugin"
fi

if ! have pwsh "$(v_pwsh)" "$PWSH_VERSION"; then
  get "https://github.com/PowerShell/PowerShell/releases/download/v$PWSH_VERSION/powershell-$PWSH_VERSION-linux-x64.tar.gz" pwsh.tgz; sha pwsh.tgz "$PWSH_SHA"
  rm -rf "$OPT/pwsh" && mkdir -p "$OPT/pwsh" && tar -xzf "$TMP/pwsh.tgz" -C "$OPT/pwsh" && chmod +x "$OPT/pwsh/pwsh"
  ln -sf "$OPT/pwsh/pwsh" "$BIN/pwsh"
fi

if ! have node "$(v_node)" "$NODE_VERSION"; then
  get "https://nodejs.org/dist/v$NODE_VERSION/node-v$NODE_VERSION-linux-x64.tar.xz" node.txz; sha node.txz "$NODE_SHA"
  rm -rf "$OPT/node" && mkdir -p "$OPT/node" && tar -xJf "$TMP/node.txz" -C "$OPT/node" --strip-components=1
  for b in node npm npx; do ln -sf "$OPT/node/bin/$b" "$BIN/$b"; done
fi

# terraform-docs: lab/terraform/tools/module-docs.sh writes the module READMEs
# with it, and lab-tests.yml fails a PR whose READMEs are old (chapter 19).
if ! have terraform-docs "$(v_tfdocs)" "$TFDOCS_VERSION"; then
  get "https://github.com/terraform-docs/terraform-docs/releases/download/v$TFDOCS_VERSION/terraform-docs-v${TFDOCS_VERSION}-linux-amd64.tar.gz" tfdocs.tgz; sha tfdocs.tgz "$TFDOCS_SHA"
  tar -xzf "$TMP/tfdocs.tgz" -C "$TMP" terraform-docs && install -m 0755 "$TMP/terraform-docs" "$BIN/terraform-docs"
fi

# PowerShell modules, CurrentUser scope, the versions lab-tests.yml installs.
for spec in "Pester $PESTER_VERSION" "PSScriptAnalyzer $PSSA_VERSION" $(for m in $GRAPH_MODULES; do echo "$m@$GRAPH_VERSION"; done); do
  spec="${spec/@/ }"; name="${spec% *}"; ver="${spec#* }"
  if ! have "$name" "$(v_mod "$name" "$ver")" "$ver"; then
    "$BIN/pwsh" -NoProfile -NoLogo -Command "Set-PSRepository PSGallery -InstallationPolicy Trusted; Install-Module $name -RequiredVersion $ver -Scope CurrentUser -Force -SkipPublisherCheck -ErrorAction Stop" >/dev/null
  fi
done

[ "$CHECK" = 1 ] && exit "$FAIL"

{
  echo "# Recorded by lab/setup/install-wsl-tools.sh on $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  say terraform "$(v_tf)   (TERRAFORM_BIN=$BIN/terraform-$TF_VERSION)"
  say gh "$(v_gh)"; say az "$(v_az)"; say aws "$(v_aws)"; say session-manager-plugin "$(v_ssm)"
  say pwsh "$(v_pwsh)"; say node "$(v_node)"; say terraform-docs "$(v_tfdocs)"; say jq "$(jq --version 2>/dev/null)"; say python3 "$(python3 --version 2>&1)"
  say Pester "$(v_mod Pester "$PESTER_VERSION")"; say PSScriptAnalyzer "$(v_mod PSScriptAnalyzer "$PSSA_VERSION")"
  for m in $GRAPH_MODULES; do say "$m" "$(v_mod "$m" "$GRAPH_VERSION")"; done
} | tee "$REC"
echo "Recorded in $REC. Add to ~/.bashrc:  export TERRAFORM_BIN=$BIN/terraform-$TF_VERSION"
