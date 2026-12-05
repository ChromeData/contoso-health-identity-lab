#!/usr/bin/env python3
"""smoke_client.py - drive the SCIM endpoint the way Entra provisioning does.

Standard library only. Used by smoke-test.sh against a local container. It
sends the same request shapes that Microsoft Learn documents for the Entra
provisioning service ("Develop a SCIM endpoint", requests in the Users
section):

  1. GET  /scim/Users?filter=userName eq "<upn>"      -> empty list (match)
  2. POST /scim/Users                                 -> 201, an id   (create)
  3. GET  /scim/Users?filter=userName eq "<upn>"      -> 1 result     (match)
  4. PATCH replace displayName                        -> 200/204      (update)
  5. PATCH replace active false                       -> 200/204      (disable)
  6. GET  /scim/Users/<id>                            -> active false (proof)

Modes:
  --mode debug    the Debug image: an HS256 token signed with the key the
                  container was started with (dev branch of the sample).
  --mode release  the Release image: the same calls with NO token and with a
                  forged token must all be refused (401). This proves the
                  production branch validates tokens. It cannot prove that a
                  real Entra token is accepted: that is a tenant-time check.

Exit 0 only when every expectation holds. Prints one line per step.
"""
import argparse
import base64
import hashlib
import hmac
import json
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

SCIM_USER = "urn:ietf:params:scim:schemas:core:2.0:User"
SCIM_PATCH = "urn:ietf:params:scim:api:messages:2.0:PatchOp"


def b64url(raw: bytes) -> str:
    return base64.urlsafe_b64encode(raw).rstrip(b"=").decode("ascii")


def hs256_token(key: str, issuer: str, audience: str, lifetime_s: int = 600) -> str:
    """A compact JWS (HS256). Only the Debug image accepts it."""
    now = int(time.time())
    header = {"alg": "HS256", "typ": "JWT"}
    claims = {"iss": issuer, "aud": audience, "nbf": now - 60, "iat": now - 60, "exp": now + lifetime_s}
    signing_input = b64url(json.dumps(header, separators=(",", ":")).encode()) + "." + \
        b64url(json.dumps(claims, separators=(",", ":")).encode())
    sig = hmac.new(key.encode("utf-8"), signing_input.encode("ascii"), hashlib.sha256).digest()
    return signing_input + "." + b64url(sig)


def call(base, method, path, token=None, body=None):
    data = None if body is None else json.dumps(body).encode("utf-8")
    req = urllib.request.Request(base.rstrip("/") + path, data=data, method=method)
    req.add_header("Accept", "application/scim+json")
    if data is not None:
        req.add_header("Content-Type", "application/scim+json")
    if token:
        req.add_header("Authorization", "Bearer " + token)
    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            raw = resp.read()
            try:
                return resp.status, (json.loads(raw) if raw else None)
            except ValueError:
                # Not JSON (the upstream sample's auth-failure handler writes
                # plain text with HTTP 200; the Dockerfile removes it).
                return resp.status, None
    except urllib.error.HTTPError as err:
        raw = err.read()
        try:
            return err.code, json.loads(raw) if raw else None
        except ValueError:
            return err.code, None


def user_filter(upn):
    return "/scim/Users?filter=" + urllib.parse.quote('userName eq "%s"' % upn)


def new_user_body(upn):
    return {
        "schemas": [SCIM_USER],
        "externalId": upn.split("@")[0],
        "userName": upn,
        "active": True,
        "displayName": "Smoke Test",
        "name": {"givenName": "Smoke", "familyName": "Test"},
        "emails": [{"primary": True, "type": "work", "value": upn}],
    }


def patch_body(path, value):
    return {"schemas": [SCIM_PATCH], "Operations": [{"op": "Replace", "path": path, "value": value}]}


def is_inactive(user):
    """The sample stores booleans as given; Entra sends the string "False"."""
    if not isinstance(user, dict):
        return False
    return str(user.get("active")).lower() == "false"


def run_debug(base, token, upn):
    results = []

    def step(name, ok, detail=""):
        results.append(ok)
        print(("PASS " if ok else "FAIL ") + name + ((" - " + detail) if detail else ""))

    status, body = call(base, "GET", user_filter(upn), token)
    step("match before create returns an empty list", status == 200 and (body or {}).get("totalResults", 0) == 0,
         "HTTP %s" % status)

    status, body = call(base, "POST", "/scim/Users", token, new_user_body(upn))
    uid = (body or {}).get("id")
    step("create returns 201 and an id", status == 201 and bool(uid), "HTTP %s" % status)
    if not uid:
        return False

    status, body = call(base, "GET", user_filter(upn), token)
    step("match after create finds exactly one user", status == 200 and (body or {}).get("totalResults") == 1,
         "HTTP %s" % status)

    status, _ = call(base, "PATCH", "/scim/Users/" + uid, token, patch_body("displayName", "Smoke Test Updated"))
    step("update (PATCH displayName) is accepted", status in (200, 204), "HTTP %s" % status)

    status, _ = call(base, "PATCH", "/scim/Users/" + uid, token, patch_body("active", "False"))
    step("disable (PATCH active False) is accepted", status in (200, 204), "HTTP %s" % status)

    status, body = call(base, "GET", "/scim/Users/" + uid, token)
    step("the user now reads back inactive with the new name",
         status == 200 and is_inactive(body) and (body or {}).get("displayName") == "Smoke Test Updated",
         "HTTP %s active=%s" % (status, (body or {}).get("active")))
    return all(results)


def run_release(base, upn, key):
    results = []

    def step(name, ok, detail=""):
        results.append(ok)
        print(("PASS " if ok else "FAIL ") + name + ((" - " + detail) if detail else ""))

    status, _ = call(base, "GET", user_filter(upn))
    step("no token is refused", status == 401, "HTTP %s" % status)
    forged = hs256_token(key, "https://sts.windows.net/00000000-0000-0000-0000-000000000000/",
                         "8adf8e6e-67b2-4cf2-a259-e3dc5476c621")
    status, _ = call(base, "GET", user_filter(upn), forged)
    step("a self-signed token with the right issuer and audience is refused", status == 401, "HTTP %s" % status)
    status, _ = call(base, "POST", "/scim/Users", forged, new_user_body(upn))
    step("create with a forged token is refused", status == 401, "HTTP %s" % status)
    status, _ = call(base, "GET", "/scim/token")
    step("the sample's anonymous token issuer is gone", status in (401, 404), "HTTP %s" % status)
    return all(results)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--base", required=True, help="e.g. http://127.0.0.1:24080")
    ap.add_argument("--mode", choices=("debug", "release"), required=True)
    ap.add_argument("--key", default="", help="HS256 key the Debug container was started with")
    ap.add_argument("--upn", default="smoke.test@contoso-health-lab.example")
    args = ap.parse_args(argv)
    if args.mode == "debug":
        if len(args.key) < 32:
            print("FAIL the Debug mode needs --key of at least 32 characters")
            return 2
        token = hs256_token(args.key, "Microsoft.Security.Bearer", "Microsoft.Security.Bearer")
        ok = run_debug(args.base, token, args.upn)
    else:
        ok = run_release(args.base, args.upn, args.key or ("x" * 32))
    print("RESULT " + ("PASS" if ok else "FAIL"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
