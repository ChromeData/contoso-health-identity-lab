#!/usr/bin/env bash
# Offline test for aws-oidc-proof.sh: stub curl (GitHub's OIDC endpoint) and
# stub aws (STS, IAM, SSO). No GitHub, no AWS, no token.
#   bash lab/oidc/aws/tests/aws-oidc-proof.test.sh
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
PROOF="$HERE/../aws-oidc-proof.sh"
pass=0; failn=0
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin"

# curl stub: returns {"value": <fake JWT>} whose aud is the requested audience.
cat > "$T/bin/curl" <<'STUB'
#!/usr/bin/env bash
url="${@: -1}"; aud="${url##*audience=}"
python3 - "$aud" <<'PY'
import sys, json, base64
b = lambda o: base64.urlsafe_b64encode(json.dumps(o).encode()).decode().rstrip("=")
sub = "repo:contoso-health@1234567/contoso-health-identity-lab@7654321:ref:refs/heads/" + ("main" if __import__("os").environ.get("STUB_BRANCH","main") == "main" else "feature")
print(json.dumps({"value": b({"alg":"RS256"}) + "." + b({"sub": sub, "aud": sys.argv[1]}) + ".SIGNATURE-SECRET-PART"}))
PY
STUB
# aws stub: behaviour from STUB_* switches.
cat > "$T/bin/aws" <<'STUB'
#!/usr/bin/env bash
case "$1 $2" in
  "sts assume-role-with-web-identity")
    tok=""; while [ $# -gt 0 ]; do [ "$1" = "--web-identity-token" ] && tok="$2"; shift; done
    aud="$(python3 -c 'import sys,json,base64;p=sys.argv[1].split(".")[1];p+="="*(-len(p)%4);print(json.loads(base64.urlsafe_b64decode(p))["aud"])' "$tok")"
    if [ "$aud" != "sts.amazonaws.com" ] && [ "${STUB_ACCEPT_ANY_AUD:-0}" != 1 ]; then echo "An error occurred (InvalidIdentityToken) when calling the AssumeRoleWithWebIdentity operation: Incorrect token audience" >&2; exit 254; fi
    if [ "${STUB_BRANCH:-main}" != main ] && [ "${STUB_TRUST_ANY_BRANCH:-0}" != 1 ]; then echo "An error occurred (AccessDenied) when calling the AssumeRoleWithWebIdentity operation: Not authorized to perform sts:AssumeRoleWithWebIdentity" >&2; exit 254; fi
    echo '{"Credentials":{"AccessKeyId":"ASIAEXAMPLE","SecretAccessKey":"STUB-SECRET-ACCESS-KEY","SessionToken":"STUB-SESSION-TOKEN"}}' ;;
  "sts get-caller-identity") echo "arn:aws:sts::123456789012:assumed-role/gh-oidc-aws-identitycenter-readonly/gh-run-42" ;;
  "sso-admin list-instances") echo "INSTANCES arn:aws:sso:::instance/ssoins-1111111111111111" ;;
  "iam create-user")
    if [ "${STUB_WRITE_ALLOWED:-0}" = 1 ]; then echo '{"User":{}}'; exit 0; fi
    echo "An error occurred (AccessDenied) when calling the CreateUser operation: explicit deny" >&2; exit 254 ;;
  *) echo "unexpected aws $*" >&2; exit 2 ;;
esac
STUB
chmod +x "$T/bin/curl" "$T/bin/aws"

run() { # name expected_exit env...
  local name="$1" want="$2"; shift 2
  out="$(cd "$T" && env PATH="$T/bin:$PATH" AWS_ROLE_ARN=arn:aws:iam::123456789012:role/gh-oidc-aws-identitycenter-readonly \
    ACTIONS_ID_TOKEN_REQUEST_URL='https://gh.example.test/token?x=1' ACTIONS_ID_TOKEN_REQUEST_TOKEN=REQ-BEARER GITHUB_RUN_ID=42 \
    SUMMARY_PATH="$T/s.json" "$@" bash "$PROOF" 2>&1)"; rc=$?
  # ::add-mask:: lines are GitHub's own masking command (the runner hides the
  # value from the log); every OTHER line must be free of tokens and keys.
  if [ "$rc" = "$want" ] && ! grep -v '^::add-mask::' <<<"$out" | grep -q "STUB-SECRET-ACCESS-KEY\|STUB-SESSION-TOKEN\|SIGNATURE-SECRET-PART\|REQ-BEARER"; then
    pass=$((pass+1)); echo "ok   $name"
  else
    failn=$((failn+1)); echo "FAIL $name (exit $rc, want $want)"; echo "$out" | sed 's/^/     /'
  fi
}

run "main: role session, read allowed, write denied, wrong audience refused" 0 EXPECT=allow
run "other branch: AWS refuses the role, as designed" 0 EXPECT=deny STUB_BRANCH=feature
run "WRONG CASE: the trust lets another branch in" 1 EXPECT=deny STUB_BRANCH=feature STUB_TRUST_ANY_BRANCH=1
run "WRONG CASE: the read-only role can write" 1 EXPECT=allow STUB_WRITE_ALLOWED=1
run "WRONG CASE: AWS accepts a token minted for Entra" 1 EXPECT=allow STUB_ACCEPT_ANY_AUD=1
run "the summary file says as designed" 0 EXPECT=allow
grep -q '"asDesigned": true' "$T/s.json" && { pass=$((pass+1)); echo "ok   summary asDesigned true"; } || { failn=$((failn+1)); echo "FAIL summary"; }

echo "$pass passed, $failn failed"
[ "$failn" -eq 0 ]
