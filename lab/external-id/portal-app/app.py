"""app.py - the Contoso Health patient-portal sample (backlog D01, ADR 0070).

A tiny Flask app that signs a patient in to the External ID tenant with
OpenID Connect (authorization code flow with PKCE, public client, no secret)
through MSAL for Python, and shows the patient's name, email and preferred
clinic. Listens on 127.0.0.1 only.

Run (runbook D01 step 7), from this folder:
    python -m venv .venv && .venv/bin/pip install -r requirements.txt
    PORTAL_TENANT_SUBDOMAIN=contosohealthpatients PORTAL_CLIENT_ID=<id> .venv/bin/python app.py
Then open http://localhost:24500/ and choose "Sign up or sign in".

Status: built, unit-tested (portal_config only), not run against a tenant.
"""
import secrets

import msal
from flask import Flask, redirect, render_template_string, request, session, url_for

import portal_config

CFG = portal_config.load()
app = Flask(__name__)
app.secret_key = secrets.token_bytes(32)  # per process; sessions end with it
app.config.update(SESSION_COOKIE_HTTPONLY=True, SESSION_COOKIE_SAMESITE="Lax")

PAGE = """<!doctype html><title>Contoso Health patient portal (lab)</title>
<h1>Contoso Health patient portal (lab)</h1>
{% if user %}<p>Signed in.</p><ul>{% for k, v in user.items() %}<li><b>{{k}}</b>: {{v}}</li>{% endfor %}</ul>
<p><a href="{{ url_for('logout') }}">Sign out</a></p>
{% else %}<p><a href="{{ url_for('login') }}">Sign up or sign in</a></p>{% endif %}"""


def msal_app():
    return msal.PublicClientApplication(CFG["client_id"], authority=CFG["authority"])


@app.route("/")
def index():
    return render_template_string(PAGE, user=session.get("user"))


@app.route("/login")
def login():
    flow = msal_app().initiate_auth_code_flow(CFG["scopes"], redirect_uri=CFG["redirect_uri"])
    session["flow"] = flow
    return redirect(flow["auth_uri"])


@app.route("/auth/callback")
def callback():
    flow = session.pop("flow", None)
    if not flow:
        return redirect(url_for("index"))
    result = msal_app().acquire_token_by_auth_code_flow(flow, request.args)
    claims = result.get("id_token_claims") if isinstance(result, dict) else None
    if not claims or not portal_config.same_tenant(claims, CFG["client_id"]):
        return "Sign-in failed: %s" % (result.get("error_description", "no ID token") if isinstance(result, dict) else "unknown"), 401
    session["user"] = portal_config.shown_claims(claims)
    return redirect(url_for("index"))


@app.route("/logout")
def logout():
    session.clear()
    return redirect(CFG["authority"] + "oauth2/v2.0/logout?post_logout_redirect_uri=" + "http://localhost:%d/" % CFG["port"])


if __name__ == "__main__":
    app.run(host="127.0.0.1", port=CFG["port"], debug=False)
