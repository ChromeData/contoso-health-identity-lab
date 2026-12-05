#!/usr/bin/env bash
# =============================================================================
# lab/bloodhound/transfer.sh - a throwaway, private place for the SharpHound
# zip of backlog D09 (ADR 0078, amendment 2026-12-05). Run it as the lab
# operator, in an owner-opened write session (ADR 0030):
#
#   lab/scripts/operator/op bash lab/bloodhound/transfer.sh up
#   lab/scripts/operator/op bash lab/bloodhound/transfer.sh url before.zip \
#     | lab/scripts/dc/run-on-dc.py lab/scripts/dc/hardening/Invoke-SharpHound.ps1 \
#         --param Apply=yes --secret UploadUrl=stdin:UploadUrl
#   lab/scripts/operator/op bash lab/bloodhound/transfer.sh get before.zip ~/d09/before.zip
#   lab/scripts/operator/op bash lab/bloodhound/transfer.sh down
#
# WHY NOT THE EVIDENCE STORE: it is WORM. Its account-level immutability keeps
# every new blob for 6 years (modules/evidence-store), and a SharpHound zip is
# a full map of the domain's users, groups and rights. The review needs the
# zip for one hour, then never again. It also has no `bloodhound` container,
# and its firewall admits the operator's IP only, not DC01's NAT address.
#
# WHAT `up` MAKES (all in its own resource group, deleted by `down`):
#   * one StorageV2 account, LRS, TLS 1.2, HTTPS only, shared key OFF (Entra
#     sign-in only), no anonymous access, firewall default Deny;
#   * firewall rules for DC01's NAT gateway address (pip-natgw-vm-dc01, the
#     address DC01's traffic leaves from) and for THIS PC's public address;
#   * one private container, `bloodhound`;
#   * Storage Blob Data Contributor for the signed-in identity on that
#     account only (needed to sign a user delegation SAS and to download).
# `url` signs a user delegation SAS (no account key exists) for ONE blob:
# create + write only, one hour. It prints {"UploadUrl": "..."} for
# run-on-dc.py's stdin; the SAS never reaches argv or a log.
#
# Not on the hub day: with N01's firewall in place, DC01's traffic leaves
# through the firewall, which does not allow *.blob.core.windows.net.
# Cost: a few cents of storage for the hour; nothing after `down`.
# =============================================================================
set -euo pipefail

RG="${D09_TRANSFER_RG:-rg-d09-transfer}"
LOC="${D09_TRANSFER_LOCATION:-eastus2}"
LAB_RG="${LAB_RG:-rg-identity-lab}"
NAT_PIP="${D09_NAT_PIP:-pip-natgw-vm-dc01}"
CONTAINER="bloodhound"

die() { echo "transfer.sh: $*" >&2; exit 1; }

account_name() {
  local suffix="${LAB_SUFFIX:-}"
  [[ "$suffix" =~ ^[a-z0-9]{1,14}$ ]] || die "set LAB_SUFFIX (lower-case letters and digits, as in the other lab names)"
  echo "stbhxfer${suffix}"
}

blob_name() {
  [[ "${1:-}" =~ ^[A-Za-z0-9._-]{1,60}\.zip$ ]] || die "the blob name must end in .zip (letters, digits, . _ -)"
  echo "$1"
}

case "${1:-}" in
  up)
    acct="$(account_name)"
    nat_ip="$(az network public-ip show -g "$LAB_RG" -n "$NAT_PIP" --query ipAddress -o tsv)"
    [ -n "$nat_ip" ] || die "no address on $NAT_PIP: is DC01's NAT gateway there (enable_dc)?"
    pc_ip="$(curl -4 -fsS https://api.ipify.org)"
    [[ "$pc_ip" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]] || die "could not read this PC's public IPv4"
    az group create -n "$RG" -l "$LOC" --tags purpose=d09-transfer delete-after=same-day -o none
    az storage account create -n "$acct" -g "$RG" -l "$LOC" --sku Standard_LRS --kind StorageV2 \
      --min-tls-version TLS1_2 --https-only true --allow-shared-key-access false \
      --allow-blob-public-access false --default-action Deny -o none
    az storage account network-rule add -g "$RG" --account-name "$acct" --ip-address "$nat_ip" -o none
    az storage account network-rule add -g "$RG" --account-name "$acct" --ip-address "$pc_ip" -o none
    me="$(az ad signed-in-user show --query id -o tsv 2>/dev/null || az account show --query user.name -o tsv)"
    acct_id="$(az storage account show -n "$acct" -g "$RG" --query id -o tsv)"
    az role assignment create --assignee "$me" --role "Storage Blob Data Contributor" --scope "$acct_id" -o none
    echo "made $acct in $RG; firewall: DC01's NAT address and this PC. Wait about 5 minutes for the role, then:"
    for _ in 1 2 3 4 5 6 7 8 9 10; do
      if az storage container create -n "$CONTAINER" --account-name "$acct" --auth-mode login -o none 2>/dev/null; then
        echo "container $CONTAINER: ready"; exit 0
      fi
      sleep 30
    done
    die "the container could not be made (role not active yet?): run 'up' again in a few minutes"
    ;;
  url)
    acct="$(account_name)"; blob="$(blob_name "${2:-}")"
    expiry="$(date -u -d '+1 hour' +%Y-%m-%dT%H:%MZ)"
    sas="$(az storage blob generate-sas --as-user --auth-mode login --account-name "$acct" \
      -c "$CONTAINER" -n "$blob" --permissions cw --expiry "$expiry" --https-only -o tsv)"
    [ -n "$sas" ] || die "no SAS returned"
    python3 -I -c 'import json,sys; print(json.dumps({"UploadUrl": sys.argv[1]}))' \
      "https://${acct}.blob.core.windows.net/${CONTAINER}/${blob}?${sas}"
    ;;
  get)
    acct="$(account_name)"; blob="$(blob_name "${2:-}")"; dest="${3:?usage: transfer.sh get <blob.zip> <file>}"
    mkdir -p "$(dirname "$dest")"
    ( umask 077; az storage blob download --auth-mode login --account-name "$acct" -c "$CONTAINER" -n "$blob" -f "$dest" -o none )
    echo "downloaded $blob to $dest (mode 600). Delete it after the review (runbook D09, Undo)."
    ;;
  down)
    az group delete -n "$RG" --yes
    echo "deleted $RG and every zip in it"
    ;;
  *)
    echo "usage: transfer.sh up | url <blob.zip> | get <blob.zip> <file> | down" >&2
    exit 2
    ;;
esac
