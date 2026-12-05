"""portal_config.py - pure settings and claim handling for the patient-portal
sample (backlog D01, ADR 0070). Standard library only, so the unit tests run
anywhere (tests/test_portal_config.py).

The app (app.py) signs a patient in to the EXTERNAL tenant with OpenID Connect
(authorization code flow + PKCE, public client, no secret) and shows three
claims. Nothing here talks to the network.
"""
import os
import re

GUID = re.compile(r"^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$")
SUBDOMAIN = re.compile(r"^[a-z0-9]{1,26}$")

# The only claims the page shows. Everything else in the ID token stays out of
# the page (minimum necessary: no object ids, no tenant ids on screen).
SHOWN_CLAIMS = ("name", "email", "PreferredClinic")


class ConfigError(ValueError):
    pass


def load(env=None):
    """Settings from the environment. Refuses anything that would point the
    sample at the wrong tenant or open it to the network."""
    env = os.environ if env is None else env
    sub = env.get("PORTAL_TENANT_SUBDOMAIN", "").strip().lower()
    client_id = env.get("PORTAL_CLIENT_ID", "").strip().lower()
    port = int(env.get("PORTAL_PORT", "24500"))
    if not SUBDOMAIN.match(sub):
        raise ConfigError("PORTAL_TENANT_SUBDOMAIN must be the external tenant's name (1-26 letters/digits), e.g. contosohealthpatients")
    if not GUID.match(client_id):
        raise ConfigError("PORTAL_CLIENT_ID must be the portal app's client id (a GUID)")
    if not 24000 <= port <= 24999:
        raise ConfigError("PORTAL_PORT must be in 24000-24999 (the lab's local port range)")
    return {
        "authority": authority(sub),
        "client_id": client_id,
        "port": port,
        "redirect_uri": "http://localhost:%d/auth/callback" % port,
        "scopes": [],  # openid/profile/offline_access are added by MSAL
    }


def authority(subdomain):
    """External ID authority: https://<subdomain>.ciamlogin.com/ (Learn,
    "Sign in users in a sample web app": the ciamlogin.com host, not
    login.microsoftonline.com)."""
    if not SUBDOMAIN.match(subdomain):
        raise ConfigError("bad subdomain")
    return "https://%s.ciamlogin.com/" % subdomain


def shown_claims(id_token_claims):
    """The claims the page displays. A custom attribute arrives as
    extension_<appid>_PreferredClinic; it is shown as PreferredClinic."""
    out = {}
    for key, value in (id_token_claims or {}).items():
        short = key.split("_")[-1] if key.startswith("extension_") else key
        if short in SHOWN_CLAIMS:
            out[short] = value
    if "email" not in out:
        emails = (id_token_claims or {}).get("emails") or []
        if emails:
            out["email"] = emails[0]
    return out


def same_tenant(id_token_claims, expected_client_id):
    """The token must be for this app (aud) and carry a subject."""
    claims = id_token_claims or {}
    return claims.get("aud") == expected_client_id and bool(claims.get("sub"))
