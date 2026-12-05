"""Structure tests for runbooks C04 and C05 (ADR 0083, ADR 0084).

Run: python3 -I -m unittest discover -s lab/pipelines/tests -v
Needs PyYAML (python3-yaml), as in the lab-tests job that already installs it.

What they check, offline:
  * every GitHub Action in the repo's workflows and in the C04 template is
    pinned to a full commit SHA (the lab's rule; this keeps it true);
  * the GitLab and Azure DevOps ports: images pinned by digest, tools pinned
    by SHA-256 (the same values everywhere), only the plan and apply jobs
    ask for a cloud token, the token audience is Entra's, apply runs on main
    only and behind an approval, no checkout keeps a Git credential, and no
    variable looks like a stored secret.
Each checker also runs against a broken copy and must report it, so a
checker that always says "fine" fails here.
"""
import copy
import glob
import os
import re
import unittest

import yaml

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
GITLAB = os.path.join(ROOT, "lab", "pipelines", "ports", "gitlab", ".gitlab-ci.yml")
ADO_MAIN = os.path.join(ROOT, "lab", "pipelines", "ports", "azure-devops", "azure-pipelines.yml")
ADO_TPL = os.path.join(ROOT, "lab", "pipelines", "ports", "azure-devops", "templates", "iac.yml")
ADO_TOOLS = os.path.join(ROOT, "lab", "pipelines", "ports", "azure-devops", "templates", "steps", "tools.yml")
SUPPLY = os.path.join(ROOT, "lab", "pipelines", "supply-chain", "policy-gate.yml")
GCP_LOAD = os.path.join(ROOT, "lab", "pipelines", "gcp", "gcp-analytics-load.yml")
INSTALL = os.path.join(ROOT, "lab", "policy", "install-tools.sh")

AUDIENCE = "api://AzureADTokenExchange"
SECRETISH = re.compile(r"(SECRET|PASSWORD|PASSWD|PRIVATE_KEY|CLIENT_SECRET|ACCESS_KEY)", re.I)
USES = re.compile(r"^\s*-?\s*uses:\s*([^\s#]+)", re.M)


def load(path):
    with open(path, encoding="utf-8") as fh:
        return yaml.safe_load(fh)


def text(path):
    with open(path, encoding="utf-8") as fh:
        return fh.read()


# --- checkers (each returns a list of problems) -------------------------------

def unpinned_actions(source):
    out = []
    for ref in USES.findall(source):
        if ref.startswith("./") or ref.startswith("docker://"):
            continue
        if not re.search(r"@[0-9a-f]{40}$", ref):
            out.append(ref)
    return out


def gitlab_problems(doc):
    p = []
    jobs = {k: v for k, v in doc.items() if isinstance(v, dict) and "stage" in v}
    hidden = {k: v for k, v in doc.items() if k.startswith(".") and isinstance(v, dict)}
    for name, h in hidden.items():
        img = (h.get("image") or {})
        img = img.get("name") if isinstance(img, dict) else img
        if img and not re.search(r"@sha256:[0-9a-f]{64}$", img):
            p.append(f"{name}: image not pinned by digest: {img}")
    for name, job in jobs.items():
        toks = job.get("id_tokens")
        if name in ("plan", "apply"):
            if not toks:
                p.append(f"{name}: no id_tokens (it cannot sign in without a stored secret)")
            else:
                for tname, t in toks.items():
                    if t.get("aud") != AUDIENCE:
                        p.append(f"{name}: id_token {tname} audience {t.get('aud')!r} is not {AUDIENCE}")
        elif toks:
            p.append(f"{name}: asks for a cloud token but is not plan or apply")
        for var in (job.get("variables") or {}):
            if SECRETISH.search(var):
                p.append(f"{name}: variable {var} looks like a stored secret")
    for var in (doc.get("variables") or {}):
        if SECRETISH.search(var):
            p.append(f"variables: {var} looks like a stored secret")
    plan = jobs.get("plan", {})
    if not {"checks:terraform", "checks:rules"} <= set(plan.get("needs") or []):
        p.append("plan: must need both checks jobs")
    apply = jobs.get("apply", {})
    rules = apply.get("rules") or []
    if not rules or any("CI_DEFAULT_BRANCH" not in r.get("if", "") or r.get("when") != "manual" for r in rules):
        p.append("apply: every rule must require the default branch and a manual start")
    if (apply.get("environment") or {}).get("name") != "prod":
        p.append("apply: must deploy to the protected environment prod")
    if "conftest test" not in " ".join(str(s) for s in apply.get("script", [])):
        p.append("apply: must run the rules on the plan it applies")
    return p


def ado_problems(tpl):
    p = []

    def walk(node, path="tpl"):
        if isinstance(node, dict):
            if "checkout" in node and node.get("persistCredentials") is not False:
                p.append(f"{path}: checkout without persistCredentials: false")
            if node.get("task", "").startswith("AzureCLI@") and "azureSubscription" not in (node.get("inputs") or {}):
                p.append(f"{path}: AzureCLI task without a service connection")
            for k, v in node.items():
                walk(v, f"{path}.{k}")
        elif isinstance(node, list):
            for i, v in enumerate(node):
                walk(v, f"{path}[{i}]")

    walk(tpl)
    for var in (tpl.get("variables") or {}):
        if SECRETISH.search(var):
            p.append(f"variables: {var} looks like a stored secret")
    stages = tpl.get("stages") or []
    names = [s.get("stage") for s in stages if isinstance(s, dict)]
    if "apply" in names:
        p.append("apply stage must sit under the applyEnabled template condition")
    gated = [s for s in stages if isinstance(s, dict) and any("applyEnabled" in k for k in s)]
    if not gated:
        p.append("no apply stage guarded by parameters.applyEnabled")
    else:
        inner = list(gated[0].values())[0]
        st = inner[0]
        if "refs/heads/main" not in st.get("condition", ""):
            p.append("apply: condition must require refs/heads/main")
        dep = st["jobs"][0]
        if dep.get("environment") != "prod":
            p.append("apply: deployment job must target environment prod (approvals live there)")
    return p


class Pins(unittest.TestCase):
    def test_every_action_in_repo_workflows_is_sha_pinned(self):
        bad = []
        for f in glob.glob(os.path.join(ROOT, ".github", "workflows", "*.yml")) + [SUPPLY, GCP_LOAD]:
            bad += [f"{os.path.basename(f)}: {r}" for r in unpinned_actions(text(f))]
        self.assertEqual(bad, [])

    def test_pin_checker_catches_a_tag(self):
        self.assertEqual(unpinned_actions("    - uses: actions/checkout@v4\n"), ["actions/checkout@v4"])

    def test_conftest_hash_is_the_same_everywhere(self):
        want = re.search(r'CONFTEST_SHA256="([0-9a-f]{64})"', text(INSTALL)).group(1)
        self.assertIn(want, text(GITLAB))
        self.assertIn(want, text(ADO_TPL))

    def test_supply_chain_template_writes_only_what_attestation_needs(self):
        doc = load(SUPPLY)
        self.assertEqual(doc["permissions"], {"contents": "read"})
        self.assertNotIn("permissions", doc["jobs"]["rules"])
        self.assertEqual(doc["jobs"]["sbom"]["permissions"],
                         {"contents": "read", "id-token": "write", "attestations": "write"})


class GcpLoad(unittest.TestCase):
    def test_gcp_job_has_a_token_and_no_key(self):
        doc = load(GCP_LOAD)
        job = doc["jobs"]["load"]
        self.assertEqual(job["permissions"], {"contents": "read", "id-token": "write"})
        auth = [s for s in job["steps"] if "google-github-actions/auth" in s.get("uses", "")][0]
        self.assertIn("workload_identity_provider", auth["with"])
        self.assertNotIn("credentials_json", auth["with"])
        self.assertIn("refs/heads/main", job["if"])


class GitLab(unittest.TestCase):
    def setUp(self):
        self.doc = load(GITLAB)

    def test_real_file_is_clean(self):
        self.assertEqual(gitlab_problems(self.doc), [])

    def test_broken_copies_are_caught(self):
        breaks = []
        d = copy.deepcopy(self.doc); d[".terraform"]["image"]["name"] = "hashicorp/terraform:1.16.5"; breaks.append(d)
        d = copy.deepcopy(self.doc); d["plan"]["id_tokens"]["AZURE_ID_TOKEN"]["aud"] = "https://gitlab.com"; breaks.append(d)
        d = copy.deepcopy(self.doc); d["checks:rules"]["id_tokens"] = {"T": {"aud": AUDIENCE}}; breaks.append(d)
        d = copy.deepcopy(self.doc); d["apply"]["rules"] = [{"if": "$CI_COMMIT_BRANCH", "when": "manual"}]; breaks.append(d)
        d = copy.deepcopy(self.doc); d["plan"]["variables"]["ARM_CLIENT_SECRET"] = "$X"; breaks.append(d)
        d = copy.deepcopy(self.doc); d["plan"]["needs"] = ["checks:terraform"]; breaks.append(d)
        for i, b in enumerate(breaks):
            with self.subTest(i=i):
                self.assertNotEqual(gitlab_problems(b), [])


class AzureDevOps(unittest.TestCase):
    def setUp(self):
        self.tpl = load(ADO_TPL)

    def test_main_file_extends_the_template_with_apply_off(self):
        main = load(ADO_MAIN)
        self.assertEqual(main["extends"]["template"], "templates/iac.yml")
        self.assertIs(main["extends"]["parameters"]["applyEnabled"], False)

    def test_real_template_is_clean(self):
        self.assertEqual(ado_problems(self.tpl), [])

    def test_every_stage_can_run_on_the_self_hosted_pool(self):
        # ADR 0084 amendment: the free self-hosted job is the default.
        main = load(ADO_MAIN)
        self.assertEqual(main["extends"]["parameters"]["selfHostedPool"], "Default")
        t = text(ADO_TPL)
        self.assertEqual(t.count("${{ if eq(parameters.selfHostedPool, '') }}:"), 3)
        self.assertEqual(t.count("name: ${{ parameters.selfHostedPool }}"), 3)

    def test_tools_are_hash_checked(self):
        t = text(ADO_TOOLS)
        self.assertEqual(t.count("sha256sum -c -"), 2)
        self.assertRegex(self.tpl["variables"]["TERRAFORM_SHA256"], r"^[0-9a-f]{64}$")

    def test_broken_copies_are_caught(self):
        breaks = []
        d = copy.deepcopy(self.tpl); d["stages"][1]["jobs"][0]["steps"][0]["persistCredentials"] = True; breaks.append(d)
        d = copy.deepcopy(self.tpl); del d["stages"][1]["jobs"][0]["steps"][2]["inputs"]["azureSubscription"]; breaks.append(d)
        d = copy.deepcopy(self.tpl); d["variables"]["ARM_CLIENT_SECRET"] = "x"; breaks.append(d)
        d = copy.deepcopy(self.tpl)
        key = [k for k in d["stages"][2]][0]
        d["stages"][2][key][0]["condition"] = "succeeded()"
        breaks.append(d)
        d = copy.deepcopy(self.tpl); d["stages"].append({"stage": "apply"}); breaks.append(d)
        for i, b in enumerate(breaks):
            with self.subTest(i=i):
                self.assertNotEqual(ado_problems(b), [])


if __name__ == "__main__":
    unittest.main()
