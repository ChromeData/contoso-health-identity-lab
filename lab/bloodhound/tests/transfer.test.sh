#!/usr/bin/env bash
# Offline test of lab/bloodhound/transfer.sh with stub az and curl on PATH.
#   bash lab/bloodhound/tests/transfer.test.sh
# Checks: the account is private (shared key off, no anonymous access,
# firewall Deny), the firewall admits exactly DC01's NAT address and the PC,
# the SAS is create+write for one blob and travels as JSON on stdout, bad
# names are refused, and `down` deletes the whole resource group.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
script="$here/../transfer.sh"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin"
log="$tmp/calls.log"; : >"$log"

cat >"$tmp/bin/az" <<'EOF'
#!/usr/bin/env bash
echo "az $*" >>"$CALLS"
case "$*" in
  "network public-ip show"*) echo "198.51.100.40" ;;
  "ad signed-in-user show"*) echo "44444444-4444-4444-4444-444444444444" ;;
  "storage account show"*) echo "/subscriptions/x/resourceGroups/rg-d09-transfer/providers/Microsoft.Storage/storageAccounts/stbhxfertest" ;;
  "storage blob generate-sas"*) echo "se=2026-12-05T10%3A00Z&sp=cw&sv=2024-11-04&sr=b&skoid=x&sig=abc%3D" ;;
esac
exit 0
EOF
cat >"$tmp/bin/curl" <<'EOF'
#!/usr/bin/env bash
echo "203.0.113.9"
EOF
cat >"$tmp/bin/sleep" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
chmod +x "$tmp/bin/"*
export PATH="$tmp/bin:$PATH" CALLS="$log" LAB_SUFFIX=test

fail=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }

bash "$script" up >/dev/null
check "account: shared key off, no anonymous access, firewall Deny, TLS 1.2" \
  'grep -q -- "storage account create -n stbhxfertest .*--allow-shared-key-access false --allow-blob-public-access false --default-action Deny" "$log" && grep -q -- "--min-tls-version TLS1_2" "$log"'
check "firewall admits DC01's NAT address" 'grep -q -- "network-rule add .*--ip-address 198.51.100.40" "$log"'
check "firewall admits this PC" 'grep -q -- "network-rule add .*--ip-address 203.0.113.9" "$log"'
check "only two firewall rules" '[ "$(grep -c "network-rule add" "$log")" = 2 ]'
check "data role on the one account only" 'grep -q -- "role assignment create .*Storage Blob Data Contributor --scope /subscriptions/x/resourceGroups/rg-d09-transfer/providers/Microsoft.Storage/storageAccounts/stbhxfertest" "$log"'
check "private container bloodhound" 'grep -q -- "storage container create -n bloodhound" "$log"'

out="$(bash "$script" url before.zip)"
check "url: JSON with the blob URL" 'printf "%s" "$out" | python3 -I -c "import json,sys; u=json.load(sys.stdin)[\"UploadUrl\"]; assert u.startswith(\"https://stbhxfertest.blob.core.windows.net/bloodhound/before.zip?\") and \"sp=cw\" in u and \"sig=\" in u"'
check "url: user delegation SAS, create+write, one blob" 'grep -q -- "storage blob generate-sas --as-user --auth-mode login --account-name stbhxfertest -c bloodhound -n before.zip --permissions cw" "$log"'
check "url: the URL matches Invoke-SharpHound.ps1's pattern" 'printf "%s" "$out" | python3 -I -c "import json,re,sys; u=json.load(sys.stdin)[\"UploadUrl\"]; assert re.match(r\"^https://[a-z0-9]{3,24}\.blob\.core\.windows\.net/[a-z0-9-]+/[A-Za-z0-9._-]+\.zip\?.*sig=\", u)"'

check "a name that is not .zip is refused" '! bash "$script" url before.txt 2>/dev/null'
check "no LAB_SUFFIX is refused" '! env -u LAB_SUFFIX bash "$script" url before.zip 2>/dev/null'

bash "$script" down >/dev/null
check "down deletes the resource group" 'grep -q -- "group delete -n rg-d09-transfer --yes" "$log"'

if [ "$fail" = 0 ]; then echo "transfer.test.sh: PASS"; else echo "transfer.test.sh: FAIL"; exit 1; fi
