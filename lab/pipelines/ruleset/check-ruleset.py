#!/usr/bin/env python3
"""check-ruleset.py - compare the live ruleset `main-protection` with the copy
in this folder (main-protection.json).

  python3 lab/pipelines/ruleset/check-ruleset.py           compare; exit 1 if different
  python3 lab/pipelines/ruleset/check-ruleset.py --write   replace the file with the live ruleset

Read-only on GitHub: one GET of
repos/ChromeData/contoso-health-identity-lab/rulesets/<id>.

Who can run it:
  * The owner, with the GitHub CLI signed in as a repository admin (`gh`).
    GitHub then returns the bypass list too, so the check covers it.
  * Anyone else, with no sign-in (anonymous API, public repo). GitHub does not
    return the bypass list to a non-admin, so the check covers the rules,
    the branches and the enforcement only, and says so.
A CI job could run the second form with no stored secret, but it would not see
the bypass list. It is not wired into CI.

The file keeps only fields that are safe to publish: id, name, target,
enforcement, conditions, rules and bypass_actors. It drops node_id, the
timestamps and the links. The ruleset id is public (anyone can read it).
"""

from __future__ import annotations

import json
import shutil
import subprocess
import sys
import urllib.request
from pathlib import Path

REPO = "ChromeData/contoso-health-identity-lab"
FILE = Path(__file__).resolve().parent / "main-protection.json"
KEEP = ("id", "name", "target", "enforcement", "conditions", "rules", "bypass_actors")


def fetch(ruleset_id: int) -> tuple[dict, str]:
    path = f"repos/{REPO}/rulesets/{ruleset_id}"
    if shutil.which("gh"):
        r = subprocess.run(["gh", "api", path], capture_output=True, text=True)
        if r.returncode == 0:
            return json.loads(r.stdout), "gh (signed in)"
    req = urllib.request.Request(f"https://api.github.com/{path}",
                                 headers={"User-Agent": "check-ruleset",
                                          "Accept": "application/vnd.github+json"})
    with urllib.request.urlopen(req, timeout=30) as resp:
        return json.load(resp), "anonymous"


def normalise(d: dict) -> dict:
    """Keep the published fields; sort lists whose order has no meaning."""
    out = {k: d[k] for k in KEEP if k in d}
    rules = []
    for rule in out.get("rules", []):
        rule = json.loads(json.dumps(rule))
        p = rule.get("parameters", {})
        if "required_status_checks" in p:
            p["required_status_checks"] = sorted(p["required_status_checks"], key=lambda c: c["context"])
        if "allowed_merge_methods" in p:
            p["allowed_merge_methods"] = sorted(p["allowed_merge_methods"])
        rules.append(rule)
    out["rules"] = sorted(rules, key=lambda r: r["type"])
    return out


def main(argv: list[str]) -> int:
    saved = json.loads(FILE.read_text(encoding="utf-8"))
    live_raw, how = fetch(saved["id"])
    live = normalise(live_raw)
    if len(argv) > 1 and argv[1] == "--write":
        if "bypass_actors" not in live:
            print("refused: the live answer has no bypass list (not signed in as an admin)", file=sys.stderr)
            return 2
        FILE.write_text(json.dumps(live, indent=2) + "\n", encoding="utf-8", newline="\n")
        print(f"wrote {FILE.name} from the live ruleset ({how})")
        return 0
    want = normalise(saved)
    if "bypass_actors" not in live:
        want.pop("bypass_actors", None)
        print("note: not signed in as an admin; the bypass list was not compared")
    diffs = [k for k in sorted(set(want) | set(live)) if want.get(k) != live.get(k)]
    if diffs:
        for k in diffs:
            print(f"DIFFERENT {k}:\n  file: {json.dumps(want.get(k))}\n  live: {json.dumps(live.get(k))}")
        return 1
    print(f"ruleset {live['name']} ({live['id']}): live matches {FILE.name} ({how})")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
