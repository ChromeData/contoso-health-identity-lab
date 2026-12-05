"""Write the root README, the chapter pages (demo/chapters/) and demo/RECORDING-PLAN.md from demo/chapters.py.

    python demo/build_pages.py

A chapter shows its loop only when demo/loops/<loop>.webp exists, and its full clip only when
demo/videos/<clip>.mp4 exists. Run demo/make_loops.py first, then this.
"""
import glob
import os

from chapter_links import LINKS
from chapters import CHAPTERS, GROUPS, NOTES, PREPARED, RECORDED

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
TRIAL_END = "2026-11-26"
# Said of Terraform files that are not on a branch yet: the docs pull request goes first, and the
# Terraform pull request merges on Day 0 of the walk-down, once the new tenant exists.
DAY0 = "arrives with the Terraform pull request on Day 0"


def has(rel):
    return os.path.exists(os.path.join(ROOT, rel))


def count(pattern):
    """How many files match a glob pattern from the repo root (the numbers on the front page come from the files)."""
    return len(glob.glob(os.path.join(ROOT, pattern), recursive=True))


def readme():
    clips = sum(1 for c in CHAPTERS if has(f"demo/videos/{c['clip']}.mp4"))
    o = [
        "# Contoso Health Identity Lab", "",
        "**IAM and PAM lab · Microsoft Entra ID · identity as code**", "",
        "Michael Williams · Microsoft SC-300 · CyberArk Guardian, Sentry, Defender", "",
        # The tenant dates: capture log E08 (the trials started 2026-10-26 and ended 2026-11-26).
        "I built an identity platform for a fictional hospital with 5,000 employees. It ran in a real",
        f"Microsoft Entra tenant from 2026-10-26 to {TRIAL_END}, when the trials ended. All of it is code, and",
        "the code, the tests and the evidence are here. The clips follow one new employee, Sam Rivera, from",
        "hire to departure. **In the first measured leaver run, for nurse Dana Okafor, Active Directory",
        "disabled the account 7 seconds after the HR send and Entra in less than 3 minutes.** That run sent a",
        "hand-edited HR file. With a real HR system (OrangeHRM), AD took 39 seconds from HR's click and Entra",
        "10 minutes (capture log E52, E176).", "",
        # The disclosure in the owner's wording (lab/docs/platform-details.md, "How this lab was built").
        "I built it with an AI coding assistant (Claude Code). The assistant wrote most of the code and the",
        "documents, at my direction. I set the goals, made each design decision and approved the result. I did not",
        "review every line. [How this lab was built](lab/docs/platform-details.md#how-this-lab-was-built).", "",
        f"**Today nothing runs.** The trials and the Azure subscription stopped on {TRIAL_END}. Each result has a date",
        "in the [capture log](lab/evidence/capture-log.csv). I plan to build the lab again on camera:",
        "[the walk-down](demo/walkdown/README.md).", "",
        f"The {len(CHAPTERS)} chapters of the core run each have a page, with links to the code, the test, the evidence",
        f"and the decision behind it. Chapters 1 to {min(PREPARED) - 1} show the first run, each with a short clip.",
        f"**Chapters {min(PREPARED)} to {max(PREPARED)} are prepared, not run:** built and tested with mocks for the second run.",
        "", "| Part | Chapter | Summary |", "|---|---|---|",
    ]
    for c in CHAPTERS:
        o.append(f"| {c['group']} | [{c['n']}. {c['title']}](demo/chapters/{c['loop']}.md) | {c['summary']} |")
    o += ["", "Chapters 24 to 35 were added after the others. Each one sits in its part, and the old numbers did not "
          "change, so old links still work.",
          "", f"Optional, not in the core run: [the backlog](demo/walkdown/backlog/README.md), "
          f"{count('demo/walkdown/backlog/[NDC]0*.md')} chapters on networking, identity depth and cloud platforms. "
          "Prepared, not run."]
    o += ["", f"Design decisions and risks: [{count('lab/docs/adr/0*.md')} decision records](lab/docs/adr/README.md) · "
          "[threat model](lab/docs/threat-model.md) · [risk register](lab/docs/risk-register.md) · "
          "[field notes](lab/docs/field-notes.md)",
          "", "Requirements and design: [BRD](lab/docs/brd.md) · [HLD](lab/docs/hld.md) · "
          "[Systems connected to Entra ID](lab/docs/integrations.md)",
          "", "Protocols: SAML 2.0 (AWS, ServiceNow) · OpenID Connect (Okta, Clinic Lab Results) · "
          "SCIM 2.0 (AWS, and the HR feed to Entra) · prepared, not run: OAuth 2.0 client credentials (29), "
          "OpenID Connect (Grafana, GitHub to AWS; 30), SAML 2.0 (Delinea; 31)",
          "", "## Browse the code", "",
          "| Where | What you find |", "|---|---|",
          f"| [Terraform modules](lab/terraform/README.md#modules) | {count('lab/terraform/modules/*/README.md')} modules. Each has a README with a usage example and lists of its inputs and outputs. |",
          ("| [Terraform sources](lab/terraform/docs/sources.md) | Where the Terraform code comes from. |"
           if has("lab/terraform/docs/sources.md") else
           f"| Terraform sources | Where the Terraform code comes from. The page {DAY0}. |"),
          f"| [Terraform examples](lab/terraform/examples/README.md) | {count('lab/terraform/examples/*/main.tf')} small examples. Each one runs with no sign-in. |",
          f"| [Tests](lab/terraform/docs/tests.md) | {count('lab/terraform/**/*.tftest.hcl')} Terraform test files with mocked providers, and {count('lab/scripts/powershell/tests/*.Tests.ps1')} PowerShell test files. |",
          "| [Pipeline](lab/pipelines/README.md) | A plan on each pull request, a human approval, then an apply with no stored secret. |",
          f"| [Detections](lab/kql/README.md) | {count('lab/kql/*.kql')} alarm rules, one file each. Fewer ran in Sentinel: its README has the counts. |",
          f"| [Decisions](lab/docs/adr/README.md) | {count('lab/docs/adr/0*.md')} decision records. |",
          "| [All folders](lab/README.md) | One line for each folder of the lab. |",
          "| [Changelog](CHANGELOG.md) | What changed, by version. |",
          "", "---", "",
          "Results, limits, and evidence: [`lab/docs/platform-details.md`](lab/docs/platform-details.md).",
          "How the clips are made: [`demo/README.md`](demo/README.md).", ""]
    with open(os.path.join(ROOT, "README.md"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(o))
    chapters()
    return clips


KINDS = [("code", "Code"), ("test", "Test"), ("evidence", "Evidence"), ("decision", "Decision"), ("runbook", "Runbook")]


def where(c):
    """The 'Where it lives' table of a chapter page (demo/chapter_links.py). A path that does not exist stops the build."""
    links = LINKS.get(c["clip"])
    if not links:
        raise SystemExit(f"demo/chapter_links.py has no entry for {c['clip']}")
    o = ["", "## Where it lives", "", "| | |", "|---|---|"]
    for key, name in KINDS:
        items = links.get(key) or []
        for label, path in items:
            if not has(path) and not path.startswith("lab/terraform/"):
                raise SystemExit(f"demo/chapter_links.py: {c['clip']} {key}: {path} does not exist")
        # A Terraform path that is not on this branch yet is named, not linked (see DAY0).
        cells = [f"[{label}](../../{path})" if has(path) else f"{label} ({DAY0})" for label, path in items]
        if cells:
            o.append(f"| **{name}** | " + " · ".join(cells) + " |")
    return o


def chapters():
    """One page for each chapter: demo/chapters/<loop>.md. The README table links to them."""
    out = os.path.join(HERE, "chapters")
    os.makedirs(out, exist_ok=True)
    keep = set()
    for k, c in enumerate(CHAPTERS):
        o = [f"# {c['n']}. {c['title']}", "", f"{c['group']} · [Contoso Health Identity Lab](../../README.md)", "",
             f"**{c['line']}**", ""]
        if c["n"] in NOTES:
            o += [f"- {line}" for line in NOTES[c["n"]]] + [""]
        loop, clip = f"demo/loops/{c['loop']}.webp", f"demo/videos/{c['clip']}.mp4"
        if has(loop):
            o += [f"![{c['title']}](../loops/{c['loop']}.webp)"]
            if has(clip) and c["length"]:
                o += ["", f"[Full clip, {c['length']}](../videos/{c['clip']}.mp4)"]
        elif c["n"] in PREPARED:
            o += ["**Prepared, not run.** Built and tested with mocks for the second run. Nothing here ran in a tenant "
                  "yet, so there is no clip and no evidence. The runbook says how it will run."]
        else:
            o += ["The clip for this chapter comes later."]
        o += where(c)
        nav = []
        if k > 0:
            p = CHAPTERS[k - 1]
            nav.append(f"[← {p['n']}. {p['title']}]({p['loop']}.md)")
        nav.append("[All chapters](../../README.md)")
        if k + 1 < len(CHAPTERS):
            p = CHAPTERS[k + 1]
            nav.append(f"[{p['n']}. {p['title']} →]({p['loop']}.md)")
        o += ["", "---", "", " · ".join(nav), ""]
        name = f"{c['loop']}.md"
        keep.add(name)
        with open(os.path.join(out, name), "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(o))
    for name in os.listdir(out):
        if name.endswith(".md") and name not in keep:
            os.remove(os.path.join(out, name))


def plan():
    o = [
        "# Recording plan", "",
        f"One clip for each chapter of the README. The Entra trials end on {TRIAL_END}. Record the chapters",
        "with **Yes** in the trial column before that date. Those features stop when the trials end.", "",
        "| # | Chapter | Clip file in `demo/videos/` | Status | Trial | The clip must show | Evidence |",
        "|---|---|---|---|---|---|---|",
    ]
    for c in CHAPTERS:
        if c["clip"] in RECORDED and has(f"demo/videos/{c['clip']}.mp4"):
            status = f"Recorded {RECORDED[c['clip']]['date']}"
        elif has(f"demo/videos/{c['clip']}.mp4"):
            status = "Record again"
        elif c["n"] in PREPARED:
            status = "Prepared, not run (walk-down runbook)"
        elif c["clip"] in ("N03-one-account-two-directories", "N05-the-master-key"):
            status = "Not recorded (live sign-in)"
        else:
            status = "New part: steps written, not tested"
        o.append(f"| {c['n']} | {c['title']} | `{c['clip']}.mp4` | {status} | {'Yes' if c['needs_trial'] else 'No'} "
                 f"| {c['show']} | {c['evidence'] or '-'} |")
    first = [c for c in CHAPTERS if c["needs_trial"]]
    o += [
        "", "## Record these first", "",
        f"These {len(first)} chapters use features that stop on {TRIAL_END}. Record them before the others.", "",
    ]
    o += [f"- {c['n']}. {c['title']} (`{c['clip']}`)" for c in first]
    o += [
        "", "## Rename the repo before you record", "",
        "The new name is `Contoso-Health-Identity-Lab`. The clips show the repo name, so rename first.",
        "The pipeline signs in to Azure with the repo name in its identity. A rename with no other change",
        "stops the plan, apply, drift, evidence and HR workflows. Do these steps in one session on the Mac.", "",
        "1. In `lab/terraform/envs/bootstrap/terraform.tfvars`, set `github_repo = \"Contoso-Health-Identity-Lab\"`.",
        "2. Rename the repo: `gh repo rename Contoso-Health-Identity-Lab -R ChromeData/contoso-health-identity-lab`.",
        "3. Apply the bootstrap at once: `terraform -chdir=lab/terraform/envs/bootstrap apply`. This gives the pipeline identities the new name.",
        "4. Do the same for an AWS role that trusts GitHub, if `lab/terraform/aws` has one.",
        "5. Start the plan workflow. Make sure it signs in.",
        "6. Change the name in the code and the docs with one pull request. 51 files contain it.",
        "7. Keep the folder name `~/contoso-health-identity-lab` on the Mac. The recorder uses that path.", "",
        "If a workflow cannot sign in, rename the repo back. The old name works again at once.", "",
        "## Sequence of work", "",
        "All commands run in `recording/` on the Mac.", "",
        "1. Get the branch: `git pull`, then `npm install`.",
        "2. Check the steps: `npm test`.",
        "3. Test each new part with no recording: `node cockpit.mjs --check N18`. Do the same for N19, N20, N21, N22.",
        "4. Correct a step that fails. The web steps of N18 are the most probable to fail: they find text on Entra pages.",
        "5. Build the speech points for the new lines: `npm run points`.",
        "6. Record the clips: `npm run clips`. The run stops with an error and names each part that has a failed step.",
        "7. Record N03 and N05 live. They need a person to sign in.",
        "8. Add the captions: `npm run captions -- <dir>`.",
        "9. Copy the clips to `demo/videos/` with the file names in the table.",
        "10. Build the loops: `python demo/make_loops.py`.",
        "11. Build the pages: `python demo/build_pages.py`.",
        "12. Look at each loop before you push.", "",
        "## The five new parts", "",
        "N18 to N22 were written on a Windows PC from the files in the lab. The step checker passes:",
        "each file exists and each highlight is on the correct lines. They did not run in the tenant.",
        "N19, N20 and N21 show files only. N18 opens two web pages. N22 uses the drill steps that came from N06,",
        "so N06 now stops at the incident.", "",
        "## Rules for each clip", "",
        "- Show one topic only. Stop when the chapter line is proven.",
        "- Keep each clip shorter than 3 minutes.",
        "- Use the neutral lab accounts. Show no personal mailbox, no public IP address, and no tenant ID.",
        "- A step that changes the lab shows its captured screen, with a label.", "",
        "The chapter list is `demo/chapters.py`. Change a title or a line there, then build the pages again.", "",
    ]
    with open(os.path.join(HERE, "RECORDING-PLAN.md"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(o))


if __name__ == "__main__":
    n = readme()
    plan()
    print(f"README.md: {len(CHAPTERS)} chapters, {n} with a clip. demo/RECORDING-PLAN.md written.")
