#!/usr/bin/env bash
# =============================================================================
# lab/oidc/aws/aws-oidc-proof.sh - chapter 30 (ADR 0045)
# -----------------------------------------------------------------------------
# Runs INSIDE the aws-oidc-proof workflow. Proves the workload OpenID Connect
# federation from GitHub Actions into AWS, with no AWS access key anywhere:
#   1. asks GitHub for an OIDC token with audience sts.amazonaws.com;
#   2. calls sts:AssumeRoleWithWebIdentity for the read-only role
#      (lab/terraform/aws github-oidc.tf, trust = this repo's main branch);
#      EXPECT=allow (on main): the role session works, a read is allowed and a
#      write (iam:CreateUser) is DENIED;
#      EXPECT=deny (any other branch): AWS refuses the role;
#   3. asks GitHub for a token with ANOTHER audience (the one Entra uses,
#      api://AzureADTokenExchange) and shows AWS refusing it.
# It prints the token's sub and aud claims, never a token or a credential, and
# writes aws-oidc-proof.json. Exit 0 only when every result is as designed.
# Needs: curl, python3, aws CLI v2 (all on GitHub's ubuntu runners).
# =============================================================================
set -uo pipefail
: "${AWS_ROLE_ARN:?set AWS_ROLE_ARN (terraform output -raw github_readonly_role_arn)}"
: "${ACTIONS_ID_TOKEN_REQUEST_URL:?run inside GitHub Actions with permissions id-token: write}"
: "${ACTIONS_ID_TOKEN_REQUEST_TOKEN:?run inside GitHub Actions with permissions id-token: write}"
EXPECT="${EXPECT:-allow}"
SESSION="gh-run-${GITHUB_RUN_ID:-local}"
export AWS_REGION="${AWS_REGION:-us-east-1}"
SUMMARY="${SUMMARY_PATH:-aws-oidc-proof.json}"
ok=1
results=()

note() { results+=("$1"); echo "$1"; }
fail() { ok=0; note "NOT AS DESIGNED: $1"; }

gh_token() {
  curl -sS -H "Authorization: Bearer ${ACTIONS_ID_TOKEN_REQUEST_TOKEN}" "${ACTIONS_ID_TOKEN_REQUEST_URL}&audience=$1" \
    | python3 -c 'import sys, json; print(json.load(sys.stdin)["value"])'
}
claims() {
  python3 -c 'import sys, json, base64
p = sys.argv[1].split(".")[1]; p += "=" * (-len(p) % 4)
c = json.loads(base64.urlsafe_b64decode(p)); print("sub=%s aud=%s" % (c.get("sub"), c.get("aud")))' "$1"
}
assume() {
  aws sts assume-role-with-web-identity --role-arn "$AWS_ROLE_ARN" --role-session-name "$SESSION" \
    --web-identity-token "$1" --duration-seconds 900 --output json 2>&1
}

# --- 1 and 2: the right audience -------------------------------------------
TOKEN="$(gh_token sts.amazonaws.com)"
echo "::add-mask::${TOKEN}"
note "GitHub token: $(claims "$TOKEN")"
OUT="$(assume "$TOKEN")"; RC=$?
if [ "$EXPECT" = "deny" ]; then
  if [ $RC -ne 0 ] && grep -q "AccessDenied" <<<"$OUT"; then
    note "AssumeRoleWithWebIdentity from this branch: REFUSED as designed (AccessDenied: the trust names main only)."
  else
    fail "a branch other than main got the role (or another error: $(grep -o 'An error occurred ([A-Za-z]*)' <<<"$OUT" | head -1))"
  fi
else
  if [ $RC -ne 0 ]; then
    fail "main did not get the role: $(grep -o 'An error occurred ([A-Za-z]*)' <<<"$OUT" | head -1)"
  else
    AK="$(python3 -c 'import sys, json; print(json.load(sys.stdin)["Credentials"]["AccessKeyId"])' <<<"$OUT")"
    SK="$(python3 -c 'import sys, json; print(json.load(sys.stdin)["Credentials"]["SecretAccessKey"])' <<<"$OUT")"
    ST="$(python3 -c 'import sys, json; print(json.load(sys.stdin)["Credentials"]["SessionToken"])' <<<"$OUT")"
    echo "::add-mask::${SK}"; echo "::add-mask::${ST}"
    export AWS_ACCESS_KEY_ID="$AK" AWS_SECRET_ACCESS_KEY="$SK" AWS_SESSION_TOKEN="$ST"
    WHO="$(aws sts get-caller-identity --query Arn --output text 2>&1)"
    note "Role session: ${WHO} (15 minutes, no stored key)."
    if aws sso-admin list-instances --output text >/dev/null 2>&1; then
      note "Read (sso-admin list-instances): allowed."
    else
      fail "the read-only role could not read Identity Center"
    fi
    W="$(aws iam create-user --user-name ch30-must-be-denied 2>&1)"; WRC=$?
    if [ $WRC -ne 0 ] && grep -q "AccessDenied" <<<"$W"; then
      note "Write (iam create-user): DENIED as designed (explicit Deny in the role policy)."
    else
      fail "a write was not denied"
    fi
    unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
  fi
fi

# --- 3: a token for another audience -----------------------------------------
WRONG="$(gh_token api://AzureADTokenExchange)"
echo "::add-mask::${WRONG}"
note "Second token: $(claims "$WRONG")"
OUT2="$(assume "$WRONG")"; RC2=$?
if [ $RC2 -ne 0 ] && grep -Eq "InvalidIdentityToken|AccessDenied" <<<"$OUT2"; then
  note "A token minted for Entra, sent to AWS: REFUSED as designed ($(grep -Eo 'InvalidIdentityToken|AccessDenied' <<<"$OUT2" | head -1))."
else
  fail "AWS accepted a token whose audience is not sts.amazonaws.com"
fi

python3 -c 'import json, sys; json.dump({"expect": sys.argv[2], "asDesigned": sys.argv[3] == "1", "results": sys.argv[4:]}, open(sys.argv[1], "w"), indent=2)' "$SUMMARY" "$EXPECT" "$ok" "${results[@]}"
[ $ok -eq 1 ] && echo "RESULT: as designed." || echo "RESULT: NOT as designed."
[ $ok -eq 1 ]
