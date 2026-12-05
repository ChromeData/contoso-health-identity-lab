"""Event-driven rotation of an Entra app's client secret (C08, ADR 0087).

The function (function_app.py) calls rotate() when Key Vault publishes
SecretNearExpiry for the secret, or when an operator calls the HTTP trigger.
This module holds the logic only; the two clients are passed in, so the
tests run with fakes and no network.

The order is what keeps the old credential working if anything fails:

  1. ADD a new password to the app in Entra (Graph addPassword). The old
     password still works: an app can hold several at once.
  2. WRITE the new value to Key Vault as a new version of the same secret,
     with the new expiry and the Graph keyId as a tag. Consumers that read
     the secret WITHOUT a version get the new value from now on.
     If this write fails: remove the password made in step 1 (nothing is
     left half done), report failure. The old password and the old Key
     Vault version are untouched, so every consumer keeps working.
  3. RETIRE old passwords of this app that are older than the overlap
     window (default 24 hours after their replacement was written), never
     the one just written, never one Key Vault does not know about (a
     credential someone added by hand is reported, not deleted).

Every step writes one JSON log line (no secret value, ever).
"""
from __future__ import annotations

import datetime as dt
import json
from dataclasses import dataclass, field
from typing import Callable, Protocol


class GraphClient(Protocol):
    def add_password(self, app_object_id: str, display_name: str, end: dt.datetime) -> dict: ...
    def remove_password(self, app_object_id: str, key_id: str) -> None: ...
    def list_passwords(self, app_object_id: str) -> list[dict]: ...


class VaultClient(Protocol):
    def set_secret(self, name: str, value: str, expires_on: dt.datetime, tags: dict) -> str: ...
    def list_versions(self, name: str) -> list[dict]: ...


@dataclass
class Result:
    ok: bool
    new_key_id: str | None = None
    retired: list[str] = field(default_factory=list)
    kept_unknown: list[str] = field(default_factory=list)
    error: str | None = None


def _log(emit: Callable[[str], None], step: str, **kw) -> None:
    kw = {k: v for k, v in kw.items() if k not in ("value", "secretText")}
    emit(json.dumps({"component": "secret-rotation", "step": step, **kw}, default=str, sort_keys=True))


def rotate(
    *,
    graph: GraphClient,
    vault: VaultClient,
    app_object_id: str,
    secret_name: str,
    validity_days: int = 60,
    overlap: dt.timedelta = dt.timedelta(hours=24),
    now: dt.datetime | None = None,
    emit: Callable[[str], None] = print,
) -> Result:
    if not 1 <= validity_days <= 180:
        raise ValueError("validity_days must be 1 to 180 (ADR 0087)")
    now = now or dt.datetime.now(dt.timezone.utc)
    end = now + dt.timedelta(days=validity_days)

    # 1. add
    try:
        cred = graph.add_password(app_object_id, f"rotated {now:%Y-%m-%dT%H:%MZ}", end)
    except Exception as e:  # nothing changed yet
        _log(emit, "add_password", outcome="failed", error=type(e).__name__)
        return Result(ok=False, error=f"add_password: {type(e).__name__}")
    key_id = cred["keyId"]
    _log(emit, "add_password", outcome="ok", keyId=key_id, end=end)

    # 2. write
    try:
        version = vault.set_secret(secret_name, cred["secretText"], end, {"graphKeyId": key_id, "rotatedBy": "secret-rotation"})
    except Exception as e:
        _log(emit, "set_secret", outcome="failed", error=type(e).__name__, keyId=key_id)
        try:
            graph.remove_password(app_object_id, key_id)
            _log(emit, "undo_add_password", outcome="ok", keyId=key_id)
        except Exception as e2:
            # The orphan password is unknown to Key Vault: step 3 of the next
            # run reports it, and the alarm rule sees the failed set_secret.
            _log(emit, "undo_add_password", outcome="failed", error=type(e2).__name__, keyId=key_id)
        return Result(ok=False, error=f"set_secret: {type(e).__name__}")
    _log(emit, "set_secret", outcome="ok", version=version, keyId=key_id)

    # 3. retire
    retired, unknown = [], []
    known = {}
    for v in vault.list_versions(secret_name):
        kid = (v.get("tags") or {}).get("graphKeyId")
        if kid:
            known[kid] = v
    for p in graph.list_passwords(app_object_id):
        kid = p["keyId"]
        if kid == key_id:
            continue
        if kid not in known:
            unknown.append(kid)
            continue
        replaced_at = _replaced_at(known, kid)
        if replaced_at is not None and now - replaced_at >= overlap:
            try:
                graph.remove_password(app_object_id, kid)
                retired.append(kid)
            except Exception as e:
                _log(emit, "remove_password", outcome="failed", error=type(e).__name__, keyId=kid)
    _log(emit, "retire", outcome="ok", retired=retired, keptUnknown=unknown)
    return Result(ok=True, new_key_id=key_id, retired=retired, kept_unknown=unknown)


def _replaced_at(known: dict, key_id: str) -> dt.datetime | None:
    """When the version AFTER key_id's version was written (its replacement)."""
    mine = known[key_id]["created"]
    later = sorted(v["created"] for v in known.values() if v["created"] > mine)
    return later[0] if later else None
