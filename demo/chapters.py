"""The chapter list. The README, the loops and the recording plan are all built from this file.

Each chapter: group, title, summary (table), line (one sentence under the title), clip (file name in
demo/videos, no extension), length (None = no clip yet), needs_trial (the feature stops when the
Entra trials end), show (what the clip must show), evidence (rows in lab/evidence/capture-log.csv).
"""
import json
import os
import re

GROUPS = ["Identity lifecycle", "Sign-in security", "Privileged access", "Governance and audit",
          "Detect and respond", "Platform as code", "Migrations", "Apps and agents"]

_ROWS = [
    # ---- Identity lifecycle
    (0, "HR hires an employee", "HR adds Sam. No person sets a password.",
     "HR adds Sam Rivera in OrangeHRM. The form has no password field, and no ticket goes to IT.",
     "N02-hired", "2:03", False,
     "The OrangeHRM hire form (name, job, manager), then the connector log that sends the hire.", "E91"),
    (0, "One account in two directories", "Active Directory gets the account first, then Entra ID.",
     "The new account goes to Active Directory first. Cloud Sync then makes the same account in Entra ID.",
     "N03-one-account-two-directories", None, True,
     "Sam in Active Directory, the Cloud Sync log, then Sam in Entra ID. Needs a live sign-in as Sam.", "E174, E52"),
    (0, "Access on day one", "Sam gets access from his job title.",
     "Sam gets access from his job title: an access package (made by the code change in chapter 19, before his hire), AWS sign-in through Entra, and view-only access to the patient-portal stand-in.",
     "N04-first-day-doors", "1:40", True,
     "The automatic access package, My Apps, the AWS sign-in through Entra, the patient portal.", "E19, E22, E23"),
    (0, "Request more access", "A nurse asks, her manager approves, Entra gives the access.",
     "A nurse asks for ICU apps in ServiceNow. Her manager approves, and Entra gives the access.",
     "N04b-the-service-desk", "3:12", True,
     "The ServiceNow request, the manager approval, the access package assignment in Entra.", "E92, E171, E182"),
    (0, "The employee changes jobs", "HR moves a nurse to a new department. The access follows.",
     "HR moves a nurse from Nursing to ICU. The account gets the ICU access package from the new department.",
     "N20-the-employee-changes-jobs", None, True,
     "The department change in HR, the provisioning log, the new department in Entra, the ICU package.", "E175, E52-corr"),
    (0, "The employee leaves", "Four systems disable the account with no ticket.",
     "HR ends Sam's job. Active Directory, Entra, ServiceNow, and AWS each disable the account, with no ticket.",
     "N08-leaving", "0:56", True,
     "The termination in HR, then the account disabled in AD, Entra, ServiceNow and AWS, with the times.", "E176, E187"),
    # ---- Sign-in security
    (1, "Conditional Access and MFA", "Twelve sign-in policies as code. Ten are enforced.",
     "Twelve sign-in policies are code, and ten are enforced. CA002 stays in report-only mode until each admin has a device-bound passkey (chapter 26). CA021 is written but dormant: PIM does not ask for its context until it is enforced.",
     "N18-conditional-access", None, True,
     "The policy list in Entra, one policy in Terraform, one pull request that enforces a policy, a sign-in log entry.", "E12, E30"),
    (1, "Break-glass accounts", "Two emergency accounts, out of all policies, with an alarm.",
     "Two emergency admin accounts are out of every sign-in policy (the first drill checked 11 of 11). A drill examines them, and a Sentinel rule reports each sign-in.",
     "N19-break-glass", None, True,
     "The two accounts, the exclusion test in Terraform, the drill output, the Sentinel rule.", "E49"),
    # ---- Privileged access
    (2, "Temporary admin rights", "An admin activates a role for a limited time.",
     "An admin has no standing rights. He activates the help-desk role in PIM for a limited time, with a reason.",
     "N05-the-master-key", None, True,
     "The eligible role in PIM, the activation with a reason, the active role. Needs a live admin sign-in as Raj.", "E72, E104"),
    (2, "Admin passwords and recorded sessions", "Secrets in a vault, sessions on record.",
     "Key Vault holds the admin secrets, Terraform reads a secret and keeps no copy, and Azure Bastion records the admin session. The first recorded sessions used a shared domain admin password.",
     "N11-admin-passwords-and-sessions", "3:14", False,
     "The Key Vault secrets, the Terraform state with no password, the Bastion session recording.", "E133, E182, E186"),
    (2, "Harden Active Directory", "Admin tiers on the domain controller.",
     "Admin tiers keep top admins off lower-tier computers. A short test refused the Tier 0 admin on a Tier 2 PC; no computer sits in those tiers yet. A scan shows the state before and after.",
     "N12-hardening-ad", "1:55", False,
     "The tier groups and the policy on DC01, a refused sign-in, the scan before and after.", "E116, E142, E142r"),
    (2, "Admin access in AWS and Azure", "Temporary server access and a narrow role.",
     "People reach an AWS server shell only through Session Manager, during a temporary admin window. My automation role still had standing admin and opened a shell with no activation. In Azure an admin borrows a narrow VM role.",
     "N15-aws-server-access-and-azure-least-privilege", "1:35", True,
     "The PIM group for AWS admin, a Session Manager shell, the narrow Azure role and its limits.", "E126, E127, E153"),
    # ---- Governance and audit
    (3, "Access governance", "Reviews, expiry, and blocked combinations.",
     "Access reviews, access that expires, and blocked combinations of access, each configured as code.",
     "N10-microsoft-features", "2:57", True,
     "An access review, a package with an expiry, a refused request for two packages that conflict.", "E39c, E53, E71"),
    (3, "Service accounts and robots", "An inventory of the non-human identities, with findings.",
     "The first inventory found 19 app and managed identities and 27 findings. Eight had no owner then; a re-run found none. User-type service accounts are not in this inventory.",
     "N21-service-accounts", None, False,
     "The inventory report, the findings by severity, the identities with no owner, the app management policy.", "E21, E70"),
    (3, "Audit evidence", "Seven records go to a write-once store.",
     "One click files seven evidence records in a store that the writers cannot change or delete. Each record has a SHA-256 hash. In the lab the store's policy stays Unlocked.",
     "N09-the-logbook", "1:59", False,
     "The evidence workflow run, the seven records with hashes, a delete that the writer's role refuses.", "E06, E56, E74"),
    # ---- Detect and respond
    (4, "Detection in Sentinel", "A rule in code opens an incident.",
     "A detection rule, written as code, finds an admin activation and opens an incident in Microsoft Sentinel.",
     "N06-the-cameras", "3:15", True,
     "The KQL rule file, its test, the rule in Sentinel, the incident.", "E15, E15b"),
    (4, "Detection in Splunk", "The same rules, tested in a second SIEM.",
     "The same rules in the Splunk search language, tested on the same test events. One fired on live tenant rows.",
     "N07-the-second-camera", "1:12", False,
     "The SPL search next to its KQL twin, the result in Splunk.", "E59, E61, E113"),
    (4, "Contain a compromised account", "A person approves in Teams. A playbook contains the account.",
     "A Sentinel incident asks a named approver in Teams. After the approval, a playbook revokes the sessions and disables a cloud-only account. An account from Active Directory gets a flag for a person.",
     "N22-contain-an-account", None, True,
     "The approval card in Teams, the decision on the card, the playbook code: revoke, mark, disable.", "E40, E41"),
    # Added 2026-12-01 as chapter 24 (a fixed number, the 10th field), so chapters 19 to 23 keep their numbers.
    (4, "Prove the alarms work", "Six rules never fired. Tests found one broken rule.",
     "Six Sentinel rules never fired. Five pass their tests and stay quiet on the real logs. The Kerberoasting rule failed on rows in the real log shape, and the fix is in the repo, not deployed.",
     "N24-prove-the-alarms-work", None, False,
     "The six rules with 0 alerts, the test cases and their run, the real rows, the Kerberoasting defect and its fix.", "", 24),
    # ---- Platform as code
    (5, "Change access with code", "A Terraform change goes from commit to pull request to plan.",
     "A Terraform change moves AWS access from nurses to cloud engineers, from commit to pull request to plan.",
     "N01-the-blueprints", "3:27", False,
     "The edit in VS Code, the commit, the pull request, the plan comment.", "E01"),
    (5, "Checks on the code", "Scanners that must fail on a bad file.",
     "A Kubernetes permission check, and scanners seen to fail on an unsafe file on every pull request.",
     "N16-code-checks", "1:29", False,
     "The RBAC check, the scanner self-test on a bad file, the nightly drift check.", ""),
    (5, "The lab in VS Code and GitHub", "The code, the pipeline, and the approval.",
     "The code in VS Code, the GitHub Actions runs, the pull requests, and the approval before each apply.",
     "N17-close-vscode-github", "1:18", False,
     "The repo in VS Code, the Actions runs, the pull request list, the apply approval.", ""),
    # ---- Migrations
    (6, "Move an app from AD FS", "One app's move to Entra is built and tested. The cut-over did not run.",
     "One app moves from AD FS, an older sign-in server, to Entra. The build and the tests are complete. The cut-over did not run.",
     "N13-adfs-to-entra", "1:33", False,
     "The AD FS app, the Entra app as code, the test result.", ""),
    (6, "Move the clinic from Okta", "A clinic's three Okta apps: one moved to Entra, two are blocked.",
     "The hospital bought a clinic with three apps in Okta. One app moved to Entra, with a timed rollback. A tracker from live reads shows why the other two did not move.",
     "N14-okta", "1:48", False,
     "The three apps in Okta, the tracker, the first app that trusts Entra, the rollback time.", "E58, E184"),
    # ---- Chapters 25 to 35 (added 2026-12-05, fixed numbers): PREPARED, NOT RUN. Each one is built and
    # tested with mocks for the second run (demo/walkdown); none ran in a tenant. No clip, no evidence yet.
    (1, "A passkey on a phone", "Prepared, not run: admins finish the phishing-resistant sign-in with a phone passkey.",
     "Each admin registers a device-bound passkey in Microsoft Authenticator. Then one pull request moves CA002 from report-only to enforced. A gate in code refuses that line unless the pull request carries a fresh break-glass check and the measured share of admins with a passkey at 100 %. CA021 stays report-only.",
     "N26-a-passkey-on-a-phone", None, False,
     "The passkey registration, the gate in Terraform, the one-line pull request, a sign-in that uses the passkey.", "", 26),
    (1, "Safe account recovery", "Prepared, not run: a lost sign-in comes back only after a verified callback.",
     "A caller who lost every sign-in method gets a one-time pass only after a verified callback, from a recovery role that lasts 1 hour. Two attacks on the help desk get nothing.",
     "N27-safe-account-recovery", None, False,
     "The ServiceNow verification, the PIM recovery role, the one-time pass, the two refused attacks, the alarm.", "", 27),
    (1, "Device health as a gate", "Prepared, not run: admin roles only from a managed, compliant device.",
     "A Windows 11 device built at no cost becomes compliant in Intune. A compliant device gets in; an unmanaged and a non-compliant device are refused. CA031 on the admin roles stays report-only.",
     "N32-device-health-as-a-gate", None, False,
     "The compliance policy in code, three sign-ins and their log lines, CA031's would-block list.", "", 32),
    (2, "A real PAM vault", "Prepared, not run: Delinea Secret Server, signed in through Entra.",
     "Delinea Secret Server holds the Tier-0 AD passwords. People sign in to it through Entra, rotate the passwords, and check one out with approval. Its audit goes to Sentinel.",
     "N31-a-real-pam-vault", None, False,
     "The SAML sign-in, the rotation, the approved check-out, the emergency drill and its alarm.", "", 31),
    (3, "Guest and partner access", "Prepared, not run: one partner tenant in, every other organisation out.",
     "One partner tenant may request an access package; every other organisation is blocked. Guests need MFA, the access ends after 90 days, and a review removes anyone nobody confirms.",
     "N28-guest-and-partner-access", None, False,
     "The cross-tenant settings, the request and approval, CA080, the review that removes a guest.", "", 28),
    (5, "Cost guardrails as code", "Prepared, not run: the $30 guard as budgets and a report, in code.",
     "Budgets in Azure and AWS with mail alerts, a cost-owner tag policy in Audit, and a report of spend by day against the plan. A budget is an alarm, not a stop.",
     "N33-cost-guardrails-as-code", None, False,
     "The budgets from code, the alert rule test, the spend by day, the real bill beside the estimate.", "", 33),
    (5, "Policy guardrails on", "Prepared, not run: Azure Policy in Audit, a fix by pull request, then one Deny.",
     "The two Azure Policy guardrails go on in Audit. One finding is fixed through a pull request. Then the Key Vault rule moves to Deny, and a request is refused.",
     "N34-policy-guardrails-on", None, False,
     "The compliance result before and after, the fix by pull request, the refusal and its alert.", "", 34),
    (5, "Tenant settings as tests", "Prepared, not run: Maester and the lab's own checks catch a drift.",
     "Six Maester tests and four checks of the lab's own rules read the tenant with no stored secret. One change made by hand in the portal fails both suites.",
     "N35-tenant-settings-as-tests", None, False,
     "The test run in the pipeline, the drift made by hand, the two failed checks, the fix.", "", 35),
    (7, "Identity for AI agents", "Prepared, not run: an AI agent gets one read permission and an end date.",
     "An AI agent gets its own identity: one Graph read that ends in at most 90 days (this run sets 30), a token from a GitHub job with no secret, and an alarm on any call outside that scope.",
     "N25-identity-for-ai-agents", None, False,
     "The agent identity, its one permission and end date in code, the run, the refused call, the alarm.", "", 25),
    (7, "Access between applications", "Prepared, not run: an app calls an API with no user.",
     "An application calls a protected API with its own certificate-signed token. A wrong audience, a missing role and an expired token are refused.",
     "N29-access-between-applications", None, False,
     "The two app registrations in code, the call, the three refusals.", "", 29),
    (7, "OpenID Connect: Grafana and AWS", "Prepared, not run: a person into Grafana, a workload into AWS.",
     "A person signs in to Grafana with Entra, and the role comes from the token. The pipeline reaches AWS with no key, and only from the main branch.",
     "N30-openid-connect-grafana-and-aws", None, False,
     "The Grafana sign-in and the role change, the AWS proof from main and its refusal from a branch.", "", 30),
]

# The chapters prepared for the second run and not run yet (built and tested with mocks).
PREPARED = {25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35}


def _slug(text):
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")


def _numbered(rows):
    """(number, row). A row with a 10th field keeps that number; the other rows count 1, 2, 3 in list order."""
    k = 0
    for row in rows:
        if len(row) == 10:
            yield row[9], row[:9]
        else:
            k += 1
            yield k, row


CHAPTERS = [
    dict(n=i, group=GROUPS[g], title=title, summary=summary, line=line, clip=clip, length=length,
         needs_trial=trial, show=show, evidence=evidence, loop=f"{i:02d}-{_slug(title)}",
         anchor=f"{i}-{_slug(title)}")
    for i, (g, title, summary, line, clip, length, trial, show, evidence) in _numbered(_ROWS)
]
assert len({c["n"] for c in CHAPTERS}) == len(CHAPTERS), "two chapters have the same number"
# Keep each part together (a stable sort: the list order stays inside a part). The rows of chapters
# 25 to 35 sit after Migrations in the list; this puts each one at the end of its part.
CHAPTERS.sort(key=lambda c: GROUPS.index(c["group"]))

# Extra lines on a chapter page, under its one-sentence line (chapter number -> list of lines).
# Use them for what the clip cannot say: what did not run, and what a word such as "rollback" means.
NOTES = {
    19: [
        "In the walk-down this runs on Day 3, before Sam's hire in chapter 1, so his job title has a package on day one.",
        "The same change was made twice for the first recordings (PR #200 and #204) and undone each time (#202 and #206). "
        "The rebuild makes it once, for real.",
        "I am the only human reviewer. The bot opens and merges the pull request; I approve it and the apply. "
        "When I write the change myself, my approval is a self-review. In production a second engineer approves "
        "([how this is checked](../../lab/docs/assurance.md)).",
        "Evidence: E01 is the first plan comment from the read-only PLAN identity (PR #6). E02, the first apply, "
        "ran before the reviewer gate existed (the repo was private then).",
    ],
    20: [
        "The self-test runs on every pull request, but it is not one of the five required checks "
        "(`lab/pipelines/ruleset/main-protection.json`), so a red self-test does not block a merge.",
        "For TruffleHog the self-test proves the detector, not the gate. The gate fails only on a secret that "
        "TruffleHog verifies as live, and no test file can hold a live secret (ADR 0026).",
    ],
    21: [
        "The rule: the bot opens and merges each pull request, I approve it as the code owner, and I approve each "
        "apply of the exact plan. I am the only human ([how this is checked](../../lab/docs/assurance.md)).",
    ],
    22: [
        "**Moved:** nothing. **Built and tested:** AD FS on the domain controller with 5 real sign-ins (E140), "
        "the Entra app as code, the converted claim rules, and the claims diff.",
        "**Not run:** the cut-over (`cutover.sh entra`). The domain was never federated. AD FS ran on DC01, not on a farm.",
        "**Rollback means:** `cutover.sh adfs` points the app back at AD FS. The relying party stays until the "
        "quiet-period gate passes.",
    ],
    23: [
        "**Moved:** Clinic Lab Results trusts Entra (E184): cut-over 30 s, rollback 34 s, cut-over back 26 s.",
        "**Not moved:** Clinic Billing (no billing service provider in the lab), Clinic Scheduling (a bookmark: "
        "the vendor has no SSO), the clinic users, their MFA, and the Okta app itself (active, assigned, hidden).",
        "**Rollback means:** `cutover.mjs` points the app back at Okta and shows the Okta tile again, "
        "with a targeted apply of the Okta root.",
    ],
}

# Clips recorded again with the hidden recorder (demo/publish_clips.py writes this file):
# clip name -> {"date", "length", "steps"}. A clip listed here has its length from the new file.
_RECORDED_FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "recorded.json")
RECORDED = json.load(open(_RECORDED_FILE, encoding="utf-8")) if os.path.exists(_RECORDED_FILE) else {}
for _c in CHAPTERS:
    if _c["clip"] in RECORDED:
        _c["length"] = RECORDED[_c["clip"]]["length"]
