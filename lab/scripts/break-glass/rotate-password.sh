#!/usr/bin/env bash
# =============================================================================
# lab/scripts/break-glass/rotate-password.sh
# -----------------------------------------------------------------------------
# Rotate the seeded password of ONE break-glass account (bg-admin-NN) and keep
# the new value only in the macOS login Keychain.
#
# WHO RUNS IT: the lab OWNER, signed in to `az` as a human Global
# Administrator or Privileged Authentication Administrator. Never the lab
# operator: resetting a Global Administrator's password needs one of those two
# roles (Microsoft Learn, "Privileged administrator roles that can reset
# passwords"), and the operator must not hold them. The script refuses a
# service-principal sign-in.
#
# WHY: modules/groups seeds the password with random_password, so the value
# sits in Terraform state, which the PLAN identity can read (ADR 0003). A
# read on 2026-11-07 showed lastPasswordChangeDateTime == createdDateTime for
# both accounts: the seeded value was never rotated (capture log E11f). After
# rotation the value in state is stale and useless. The resource already has
# lifecycle { ignore_changes = [password] }, so no later plan sets it back.
#
# SECRET HANDLING (repo rule: Keychain only, never argv, never printed):
#   * The password is made in a shell variable from /dev/urandom.
#   * It reaches Keychain through `security -i` on STDIN (printf is a bash
#     builtin, so the value is never in any process's argv).
#   * It reaches Graph in a mode-600 body file in a private temp dir
#     (`az rest --body @file`); the file is deleted on exit.
#   * It is written to Keychain under a "-pending" name and read back BEFORE
#     the reset, so a failed reset never leaves the account with a password
#     nobody stored. Only after Graph accepts it is it promoted to the real
#     name.
#   * The script NEVER deletes a "-pending" item it cannot prove unused. If
#     the reset outcome is unknown (for example the connection dropped after
#     Entra changed the password), the item stays. A new --apply refuses to
#     overwrite it. --resume sends that same pending value again and then
#     promotes it, so the account and the Keychain agree.
#   * Nothing here ever prints it. Never use `security -g`.
#
# USAGE
#   rotate-password.sh bg-admin-01            # dry run: checks only, changes nothing
#   rotate-password.sh bg-admin-01 --apply    # rotate
#   rotate-password.sh bg-admin-01 --resume   # finish an unfinished rotation
# Then commit the record it writes under lab/evidence/break-glass/ and add the
# capture-log row it prints. Neither names the person who ran it: the repo is
# public, and captures that name people stay private (evidence README).
# =============================================================================
set -euo pipefail
umask 077

acct="${1:-}"
mode="${2:---dry-run}"
if [[ ! "$acct" =~ ^bg-admin-[0-9]{2}$ ]]; then
  echo "usage: $0 bg-admin-NN [--apply|--resume]" >&2; exit 2
fi
case "$mode" in --apply|--resume|--dry-run) ;; *) echo "unknown option: $mode" >&2; exit 2;; esac

# kc: `security` on a Mac; on the Windows PC, Credential Manager through
# keychain_shim.py (the same calls and exit codes).
# shellcheck source=../demo/signin/keychain.sh
. "$(cd "$(dirname "$0")" && pwd)/../demo/signin/keychain.sh"
command -v az >/dev/null || { echo "az CLI not found." >&2; exit 1; }

repo="$(cd "$(dirname "$0")/../../.." && pwd)"
svc="contoso-breakglass-${acct}-password"
pending="${svc}-pending"

# --- 1. A human must be signed in (fail closed: unreadable = stop) ----------
if ! who_type="$(az account show --query user.type -o tsv 2>/dev/null)"; then
  echo "az is not signed in. Run: az login (as the owner, interactively)." >&2; exit 1
fi
if [[ "$who_type" != "user" ]]; then
  echo "Refusing: az is signed in as '$who_type'. A human admin must run this, not the lab operator." >&2; exit 1
fi
who="$(az account show --query user.name -o tsv)"

# --- 2. Find the account (fail closed: not found != could not read) --------
if ! domain="$(az rest --method get --url 'https://graph.microsoft.com/v1.0/domains' \
      --query "value[?isInitial].id | [0]" -o tsv)"; then
  echo "Could not read the tenant's domains." >&2; exit 1
fi
upn="${acct}@${domain}"
if ! user_json="$(az rest --method get \
      --url "https://graph.microsoft.com/v1.0/users/${upn}?\$select=id,userPrincipalName,accountEnabled,lastPasswordChangeDateTime,createdDateTime")"; then
  echo "Could not read ${upn} (not found, or no permission). Nothing changed." >&2; exit 1
fi
uid="$(printf '%s' "$user_json" | python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])')"
before="$(printf '%s' "$user_json" | python3 -c 'import json,sys; print(json.load(sys.stdin)["lastPasswordChangeDateTime"])')"
created="$(printf '%s' "$user_json" | python3 -c 'import json,sys; print(json.load(sys.stdin)["createdDateTime"])')"
echo "Account:        ${upn} (${uid})"
echo "Created:        ${created}"
echo "Password set:   ${before}$( [[ "$before" == "$created" ]] && echo '  <- never rotated since creation')"
echo "Signed in as:   ${who}"
echo "Keychain item:  ${svc}"

# One run per account at a time, from the pending check through promotion
# and cleanup. Two runs at once could otherwise promote a stale value over a
# newer one. mkdir is atomic. Dry runs change nothing, so they take no lock.
lock="${BG_ROTATE_LOCK_DIR:-${TMPDIR:-/tmp}}/contoso-bg-rotate-${acct}.lock"
tmp=""
cleanup() { [[ -n "$tmp" ]] && rm -rf "$tmp"; [[ -n "${have_lock:-}" ]] && rmdir "$lock" 2>/dev/null; true; }
trap cleanup EXIT
if [[ "$mode" != "--dry-run" ]]; then
  if ! mkdir "$lock" 2>/dev/null; then
    echo "Refusing: another rotation of ${acct} holds the lock (${lock})." >&2
    echo "Wait for it to finish. Remove the folder only if no other run is open." >&2
    exit 1
  fi
  have_lock=yes
fi

has_pending=no
if kc find-generic-password -s "$pending" -a "$upn" >/dev/null 2>&1; then
  has_pending=yes
  echo "Pending item:   ${pending} EXISTS (an earlier rotation did not finish; see the runbook)"
fi

if [[ "$mode" == "--dry-run" ]]; then
  echo "Dry run: nothing changed. Re-run with --apply to rotate."
  exit 0
fi

if [[ "$mode" == "--apply" && "$has_pending" == "yes" ]]; then
  echo "Refusing: ${pending} exists. It may hold the password Entra now uses." >&2
  echo "Do not delete it. Run: $0 ${acct} --resume" >&2
  exit 1
fi
if [[ "$mode" == "--resume" && "$has_pending" != "yes" ]]; then
  echo "Nothing to resume: ${pending} does not exist." >&2; exit 1
fi

# --- 3. New password, into Keychain (pending) and read back ----------------
# Letters and digits only, 40 characters (about 238 bits). No quotes, spaces
# or backslashes, so neither `security -i` parsing nor JSON can mangle it.
# Entra needs 3 of 4 character classes: loop until upper, lower and digit
# are all present.
# The bytes come from a FINITE read (head -c on the file). A pipe from an
# endless `tr </dev/urandom` into `head` kills tr with SIGPIPE, and with
# pipefail plus set -e that stopped --apply before any reset.
if [[ "$mode" == "--apply" ]]; then
  pw=""
  until [[ ${#pw} -eq 40 && "$pw" =~ [A-Z] && "$pw" =~ [a-z] && "$pw" =~ [0-9] ]]; do
    raw="$(head -c 4096 /dev/urandom | LC_ALL=C tr -dc 'A-Za-z0-9')"
    pw="${raw:0:40}"
  done
  unset raw

  printf 'add-generic-password -s %s -a %s -l "Break-glass %s password (rotation pending)" -w %s\n' \
    "$pending" "$upn" "$acct" "$pw" | kc -i >/dev/null
  readback="$(kc find-generic-password -s "$pending" -a "$upn" -w)"
  if [[ "$readback" != "$pw" ]]; then
    unset pw readback
    echo "Keychain read-back did not match. Nothing sent to Entra." >&2; exit 1
  fi
  unset readback
else
  # --resume: send the value already saved under -pending, unchanged.
  pw="$(kc find-generic-password -s "$pending" -a "$upn" -w)"
fi

# --- 4. Reset in Entra through a private body file -------------------------
tmp="$(mktemp -d)"
printf '{"passwordProfile":{"forceChangePasswordNextSignIn":false,"password":"%s"}}' "$pw" > "$tmp/body.json"
if ! az rest --method patch --url "https://graph.microsoft.com/v1.0/users/${uid}" \
      --headers 'Content-Type=application/json' --body "@$tmp/body.json" >/dev/null; then
  rm -f "$tmp/body.json"; unset pw
  # A failed call does not prove the reset did not happen. Keep the item.
  echo "The reset call failed. The outcome is UNKNOWN: Entra may already use the new password." >&2
  echo "The -pending Keychain item (${pending}) is KEPT. Do not delete it." >&2
  echo "Run: $0 ${acct} --resume" >&2
  exit 1
fi
rm -f "$tmp/body.json"

# --- 5. Promote the Keychain item -----------------------------------------
printf 'add-generic-password -U -s %s -a %s -l "Break-glass %s password" -w %s\n' \
  "$svc" "$upn" "$acct" "$pw" | kc -i >/dev/null
unset pw
kc delete-generic-password -s "$pending" -a "$upn" >/dev/null

# --- 6. Read back and write the record (no secret in it) -------------------
after="$(az rest --method get --url "https://graph.microsoft.com/v1.0/users/${uid}?\$select=lastPasswordChangeDateTime" \
  --query lastPasswordChangeDateTime -o tsv)"
if [[ "$after" == "$before" ]]; then
  echo "WARNING: lastPasswordChangeDateTime did not move yet (${after}). Re-read in a minute before recording." >&2
fi
now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
stamp="$(date -u +%Y%m%dT%H%MZ)"
mkdir -p "$repo/lab/evidence/break-glass"
rec="lab/evidence/break-glass/${stamp}-${acct}-password-rotation.json"
python3 - "$repo/$rec" "$upn" "$uid" "$before" "$after" "$svc" "$now" <<'PY'
import json, sys
path, upn, uid, before, after, svc, now = sys.argv[1:]
json.dump({
  "account": upn, "objectId": uid,
  "lastPasswordChangeBefore": before, "lastPasswordChangeAfter": after,
  # No login here: the repo is public. The owner's az sign-in shows who.
  "rotatedBy": "the lab owner (a human admin sign-in, not the operator)",
  "rotatedAtUtc": now,
  "storedIn": "macOS login Keychain, service " + svc + " (value never printed or logged)",
  "terraformState": "random_password.break_glass still holds the SEEDED value; it no longer works (ignore_changes = [password])",
}, open(path, "w"), indent=2)
open(path, "a").write("\n")
PY
sha="$(shasum -a 256 "$repo/$rec" | cut -d' ' -f1)"
echo
echo "Rotated. Read back: lastPasswordChangeDateTime ${after}."
echo "Record: ${rec}"
echo "Capture-log row to append (lab/evidence/capture-log.csv), set the id:"
echo "E__,${now},\"Break-glass password rotated (RAN · tenant): ${acct}, by the lab owner (human, not the operator), new value in the owner's Keychain only (${svc}), never printed. lastPasswordChangeDateTime ${before} -> ${after}. The seeded value in Terraform state no longer works (runbook break-glass-password-rotation.md)\",${sha},${rec},yes,owner"
