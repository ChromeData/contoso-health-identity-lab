"""Azure Functions entry points for the secret rotation (C08, ADR 0087).

Python v2 programming model. Two triggers call the same rotate():
  * Event Grid: Key Vault's Microsoft.KeyVault.SecretNearExpiry event for the
    one secret named in ROTATE_SECRET_NAME (the subscription filters it too);
  * HTTP POST /api/rotate (function key + the platform's auth): the on-demand
    rotation the runbook uses, and the first rotation that creates version 1.

Settings (app settings, identifiers only):
  KEYVAULT_URI           https://<vault>.vault.azure.net/
  ROTATE_SECRET_NAME     clinic-portal-client-secret
  TARGET_APP_OBJECT_ID   object id of the app registration app-clinic-portal
  AZURE_CLIENT_ID        client id of the function's user-assigned identity
  VALIDITY_DAYS          60

The identity holds: Key Vault Secrets Officer on the vault (write versions),
and in Graph Application.ReadWrite.OwnedBy plus ownership of ONE app,
app-clinic-portal. It cannot touch any other app.
"""
import datetime as dt
import json
import logging
import os
import urllib.request

import azure.functions as func
from azure.identity import ManagedIdentityCredential
from azure.keyvault.secrets import SecretClient

import rotator

app = func.FunctionApp(http_auth_level=func.AuthLevel.FUNCTION)
GRAPH = "https://graph.microsoft.com/v1.0"


class Graph:
    def __init__(self, cred):
        self._cred = cred

    def _call(self, method, path, body=None):
        token = self._cred.get_token("https://graph.microsoft.com/.default").token
        data = json.dumps(body).encode() if body is not None else None
        req = urllib.request.Request(f"{GRAPH}{path}", data=data, method=method,
                                     headers={"Authorization": f"Bearer {token}", "Content-Type": "application/json"})
        with urllib.request.urlopen(req, timeout=30) as r:
            raw = r.read()
            return json.loads(raw) if raw else None

    def add_password(self, app_object_id, display_name, end):
        return self._call("POST", f"/applications/{app_object_id}/addPassword",
                          {"passwordCredential": {"displayName": display_name, "endDateTime": end.isoformat()}})

    def remove_password(self, app_object_id, key_id):
        self._call("POST", f"/applications/{app_object_id}/removePassword", {"keyId": key_id})

    def list_passwords(self, app_object_id):
        return self._call("GET", f"/applications/{app_object_id}?$select=passwordCredentials")["passwordCredentials"]


class Vault:
    def __init__(self, client: SecretClient):
        self._c = client

    def set_secret(self, name, value, expires_on, tags):
        return self._c.set_secret(name, value, expires_on=expires_on, tags=tags, content_type="client-secret").properties.version

    def list_versions(self, name):
        return [{"version": p.version, "created": p.created_on, "tags": p.tags or {}}
                for p in self._c.list_properties_of_secret_versions(name)]


def _run() -> rotator.Result:
    cred = ManagedIdentityCredential(client_id=os.environ["AZURE_CLIENT_ID"])
    vault = Vault(SecretClient(os.environ["KEYVAULT_URI"], cred))
    return rotator.rotate(graph=Graph(cred), vault=vault,
                          app_object_id=os.environ["TARGET_APP_OBJECT_ID"],
                          secret_name=os.environ["ROTATE_SECRET_NAME"],
                          validity_days=int(os.environ.get("VALIDITY_DAYS", "60")),
                          emit=logging.info)


@app.event_grid_trigger(arg_name="event")
def near_expiry(event: func.EventGridEvent) -> None:
    data = event.get_json() or {}
    if event.event_type != "Microsoft.KeyVault.SecretNearExpiry" or data.get("ObjectName") != os.environ["ROTATE_SECRET_NAME"]:
        logging.info(json.dumps({"component": "secret-rotation", "step": "ignored", "type": event.event_type}))
        return
    result = _run()
    if not result.ok:
        # A raised error marks the run failed; Event Grid retries the event.
        raise RuntimeError(f"rotation failed: {result.error}")


@app.route(route="rotate", methods=["POST"])
def rotate_now(req: func.HttpRequest) -> func.HttpResponse:
    result = _run()
    body = {"ok": result.ok, "newKeyId": result.new_key_id, "retired": result.retired,
            "keptUnknown": result.kept_unknown, "error": result.error, "at": dt.datetime.now(dt.timezone.utc).isoformat()}
    return func.HttpResponse(json.dumps(body), status_code=200 if result.ok else 500, mimetype="application/json")
