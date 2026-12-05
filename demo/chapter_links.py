"""Where each chapter lives in the repo: the code, the test, the evidence, the decision (and a runbook, if there is one).

Key = the clip name in demo/chapters.py. Each value: kind -> list of (label, path from the repo root).
demo/build_pages.py puts these on the chapter page and stops with an error if a path does not exist.
"""
ADR = "lab/docs/adr/"
PS = "lab/scripts/powershell/"
TF = "lab/terraform/"
EV = "lab/evidence/"
LOG = EV + "capture-log.csv"


def log(rows):
    return (f"Capture log, {'rows' if ',' in rows or ' ' in rows else 'row'} {rows}", LOG)


LINKS = {
    # ---- Identity lifecycle
    "N02-hired": {
        "code": [("The HR system and its connector", "lab/hris/README.md"), ("The connector", "lab/hris/connector/sync.mjs"),
                 ("The inbound provisioning app", "lab/scripts/mock-hr/New-InboundProvisioningApp.ps1")],
        "test": [("Connector tests", "lab/hris/connector/tests")],
        "evidence": [log("E91")],
        "decision": [("ADR 0038: ServiceNow HR as the HR system", ADR + "0038-servicenow-hr-service-delivery-as-the-hr-system.md"),
                     ("ADR 0028: OrangeHRM as the HR system (decision 1 replaced by 0038)", ADR + "0028-orangehrm-as-the-hris.md"),
                     ("ADR 0006: API-driven inbound provisioning", ADR + "0006-api-driven-inbound-provisioning-vs-workday-connector.md")],
    },
    "N03-one-account-two-directories": {
        "code": [("Cloud Sync agent install", "lab/scripts/dc/04-Install-CloudSyncAgent.ps1"), ("Sync configuration", "lab/scripts/dc/configure-sync.py"),
                 ("The domain controller scripts", "lab/scripts/dc/README.md")],
        "test": [("Domain controller script tests", "lab/scripts/dc/tests")],
        "evidence": [log("E174, E52")],
        "decision": [("ADR 0001: Cloud Sync, not Connect Sync", ADR + "0001-cloud-sync-vs-connect-sync.md")],
    },
    "N04-first-day-doors": {
        "code": [("Access packages (Terraform)", TF + "modules/entitlement/README.md"), ("Birthright rules", "lab/iga/birthright-rules.json"),
                 ("Sign-on and provisioning for the apps", TF + "modules/apps/README.md")],
        "test": [("Entitlement tests", TF + "modules/entitlement/tests"), ("Apps tests", TF + "modules/apps/tests")],
        "evidence": [log("E19, E22, E23")],
        "decision": [("ADR 0008: Entra ID Governance for access", ADR + "0008-iga-entra-id-governance-midpoint-vs-sailpoint-saviynt.md")],
    },
    "N04b-the-service-desk": {
        "code": [("The ServiceNow build", "lab/servicenow/README.md"), ("The apply script", "lab/servicenow/apply.py")],
        "test": [("ServiceNow tests", "lab/servicenow/tests")],
        "evidence": [("The read-back of the live run", EV + "servicenow/20261107T182703Z"), log("E92, E171, E182")],
        "decision": [("ADR 0008: Entra ID Governance for access", ADR + "0008-iga-entra-id-governance-midpoint-vs-sailpoint-saviynt.md")],
    },
    "N20-the-employee-changes-jobs": {
        "code": [("The mover script", PS + "03-Mover.ps1"), ("Birthright rules", "lab/iga/birthright-rules.json")],
        "test": [("Mover tests", PS + "tests/03-Mover.Tests.ps1")],
        "evidence": [log("E175, E52-corr")],
        "decision": [("ADR 0006: API-driven inbound provisioning", ADR + "0006-api-driven-inbound-provisioning-vs-workday-connector.md")],
    },
    "N08-leaving": {
        "code": [("The leaver script", PS + "04-Leaver.ps1"), ("The leaver Logic App (Terraform)", TF + "modules/leaver-extension/README.md")],
        "test": [("Leaver tests", PS + "tests/04-Leaver.Tests.ps1"), ("Logic App tests", TF + "modules/leaver-extension/tests")],
        "evidence": [log("E176, E187")],
        "runbook": [("What the leaver does, in order, and what it does not do", "lab/hris/README.md")],
        "decision": [("ADR 0029: the leaver removes automatic packages through a Logic App", ADR + "0029-leaver-removes-birthright-packages-through-a-logic-app.md"),
                     ("ADR 0037: the leaver Logic App's Graph permission", ADR + "0037-leaver-logic-app-needs-an-app-only-graph-permission.md")],
    },
    # ---- Sign-in security
    "N18-conditional-access": {
        "code": [("The Conditional Access module", TF + "modules/conditional-access/README.md"), ("The staging flags of the lab", TF + "envs/dev/lab.tfvars")],
        "test": [("Policy tests", TF + "modules/conditional-access/tests")],
        "evidence": [log("E12, E30")],
        "decision": [("ADR 0003: exclusions and break-glass", ADR + "0003-ca-exclusions-and-break-glass.md"),
                     ("ADR 0015: risk thresholds", ADR + "0015-risk-based-conditional-access-thresholds.md"),
                     ("Design principles", "lab/docs/standards/conditional-access-design-principles.md")],
        "runbook": [("Graduate a policy", "lab/docs/runbooks/graduate-a-ca-policy.md")],
    },
    "N19-break-glass": {
        "code": [("The accounts and the group (Terraform)", TF + "modules/groups/README.md"), ("The drill script", PS + "Invoke-BreakGlassDrill.ps1"),
                 ("The alarm rule", "lab/kql/break-glass-signin.kql")],
        "test": [("Drill tests", PS + "tests/Invoke-BreakGlassDrill.Tests.ps1"), ("Break-glass script tests", "lab/scripts/break-glass/tests")],
        "evidence": [("The drill record", EV + "drills/2026-11-05T1041Z-break-glass-drill.json"), log("E49")],
        "decision": [("ADR 0003: exclusions and break-glass", ADR + "0003-ca-exclusions-and-break-glass.md")],
        "runbook": [("Break-glass drill", "lab/docs/runbooks/break-glass-drill.md")],
    },
    # ---- Privileged access
    "N05-the-master-key": {
        "code": [("The PIM module", TF + "modules/pim/README.md")],
        "test": [("PIM tests", TF + "modules/pim/tests")],
        "evidence": [log("E72, E104")],
        "decision": [("ADR 0002: PIM for Groups", ADR + "0002-pim-for-groups-vs-direct-role-eligibility.md"),
                     ("ADR 0020: activation design", ADR + "0020-pim-activation-design.md")],
        "runbook": [("PIM activation support", "lab/docs/runbooks/pim-activation-support.md")],
    },
    "N11-admin-passwords-and-sessions": {
        "code": [("The Key Vault module", TF + "modules/keyvault/README.md"), ("The state leak test", "lab/secrets/state-leak/README.md"),
                 ("Recorded sessions with Bastion", "lab/bastion/README.md")],
        "test": [("Key Vault tests", TF + "modules/keyvault/tests"), ("State leak tests", "lab/secrets/state-leak/tests")],
        "evidence": [("The state leak run", EV + "keyvault-state-leak/20261107T014803Z"), ("The Bastion recording run", EV + "bastion-session-recording/20261107T021051Z"),
                     log("E133, E186")],
        "decision": [("ADR 0036: Microsoft products for PAM", ADR + "0036-microsoft-native-pam.md")],
    },
    "N12-hardening-ad": {
        "code": [("The hardening scripts", "lab/scripts/dc/hardening/README.md"), ("Admin tiers", "lab/scripts/dc/hardening/Set-AdTiering.ps1"),
                 ("Windows LAPS", "lab/scripts/dc/hardening/Enable-WindowsLaps.ps1")],
        "test": [("The verify script", "lab/scripts/dc/hardening/Test-AdHardening.ps1"), ("Domain controller script tests", "lab/scripts/dc/tests")],
        "evidence": [("The hardening run, before and after", EV + "ad-hardening/20261107T0057Z"),
                     ("A Tier 0 admin refused on a Tier 2 PC", EV + "tier-gpo-proof/20261107T0150Z"),
                     ("The credential exposure that test caused", "lab/docs/runbooks/incident-2026-11-07-tier2-credential-exposure.md"),
                     log("E142, E142r")],
        "decision": [("ADR 0013: exposure of the domain controller", ADR + "0013-tier0-domain-controller-exposure.md"),
                     ("Privileged access standard", "lab/docs/standards/privileged-access-standard.md")],
    },
    "N15-aws-server-access-and-azure-least-privilege": {
        "code": [("The AWS side (Terraform)", TF + "aws/README.md"), ("Session Manager", TF + "aws/session-manager.tf"),
                 ("Least privilege in Azure", TF + "envs/bootstrap/least-privilege.tf")],
        "test": [("AWS tests", TF + "aws/tests"), ("Bootstrap tests", TF + "envs/bootstrap/tests")],
        "evidence": [("The Session Manager run", EV + "aws-session-manager/20261107T0113Z"), ("The Azure role run", EV + "azure-least-privilege/20261107T0230Z"),
                     log("E126, E127")],
        "decision": [("ADR 0025: AWS admin through Entra, just in time", ADR + "0025-aws-admin-just-in-time-through-entra.md")],
    },
    # ---- Governance and audit
    "N10-microsoft-features": {
        "code": [("Access packages and reviews (Terraform)", TF + "modules/entitlement/README.md"), ("Separation-of-duties rules", "lab/iga/sod-rules.json"),
                 ("The separation-of-duties report", PS + "09-SoD-Report.ps1")],
        "test": [("Report tests", PS + "tests/09-SoD-Report.Tests.ps1"), ("Entitlement tests", TF + "modules/entitlement/tests")],
        "evidence": [("The review definitions", EV + "access-reviews"), ("The separation-of-duties run", EV + "sod/20261105T101506Z"), log("E39c, E53, E71")],
        "decision": [("ADR 0012: reviews with no response, and clinical lockout", ADR + "0012-access-review-no-response-and-clinical-lockout.md")],
    },
    "N21-service-accounts": {
        "code": [("The inventory script", PS + "06-NHI-Inventory.ps1"), ("The owner list", "lab/iga/nhi-owners.json")],
        "test": [("Inventory tests", PS + "tests/06-NHI-Inventory.Tests.ps1")],
        "evidence": [("The inventory run", EV + "nhi/20261105T101425Z"), log("E21, E70")],
        "decision": [("ADR 0018: owners of non-human identities", ADR + "0018-nhi-ownership-and-agent-identity-sponsorship.md"),
                     ("Non-human identity standard", "lab/docs/standards/nhi-standard.md")],
    },
    "N09-the-logbook": {
        "code": [("The evidence workflow", ".github/workflows/evidence-pack.yml"), ("The export script", PS + "Export-EvidencePack.ps1"),
                 ("The write-once store (Terraform)", TF + "modules/evidence-store/README.md")],
        "test": [("Export tests", PS + "tests/Export-EvidencePack.Tests.ps1"), ("Store tests", TF + "modules/evidence-store/tests")],
        "evidence": [("How the evidence folder works", EV + "README.md"), log("E06, E56, E74")],
        "decision": [],
    },
    # ---- Detect and respond
    "N06-the-cameras": {
        "code": [("The rule", "lab/kql/pim-activation.kql"), ("All the rules", "lab/kql/README.md"), ("Rules to Sentinel (Terraform)", TF + "modules/monitoring/README.md")],
        "test": [("The KQL test harness", "lab/monitoring/kusto-harness/README.md"), ("Monitoring tests", TF + "modules/monitoring/tests")],
        "evidence": [("The rules on the live workspace", EV + "kusto/20261107T015206Z-workspace"), log("E15, E15b")],
        "decision": [],
    },
    "N07-the-second-camera": {
        "code": [("The same rule in SPL", "lab/splunk/detections/pim-activation.spl"), ("The Splunk stack", "lab/splunk/README.md")],
        "test": [("The replay of test events", "lab/splunk/replay-synthetic.py")],
        "evidence": [("The live run", EV + "splunk/20261105T164502Z-live"), log("E59, E61, E113")],
        "decision": [],
    },
    "N22-contain-an-account": {
        "code": [("The containment playbook", "lab/monitoring/playbook-contain.json"), ("The notify playbook", "lab/monitoring/playbook-notify.json")],
        "test": [("Monitoring tests", TF + "modules/monitoring/tests")],
        "evidence": [("The drill record", EV + "itdr/20261105T125302Z"), log("E40, E41")],
        "decision": [("ADR 0017: containment only after a person approves", ADR + "0017-approval-gated-identity-containment.md")],
        "runbook": [("Compromised identity", "lab/docs/runbooks/compromised-identity.md")],
    },
    "N24-prove-the-alarms-work": {
        "code": [("The Kerberoasting rule (fixed)", "lab/kql/kerberoast-rc4-service-ticket.kql"),
                 ("Its Splunk twin", "lab/splunk/detections/kerberoast-rc4-service-ticket.spl"), ("All the rules", "lab/kql/README.md")],
        "test": [("The KQL test harness", "lab/monitoring/kusto-harness/README.md"),
                 ("The Kerberoasting cases", "lab/monitoring/kusto-harness/cases/kerberoast-rc4-service-ticket.json")],
        "evidence": [("The detection proof", EV + "detection-proof/20261201T051529Z/README.md"),
                     ("The fix, tested", EV + "detection-proof/20261201T051529Z/fix-in-repo/README.md"),
                     ("Field note 11: the lesson", "lab/docs/field-notes.md")],
        "decision": [],
    },
    # ---- Platform as code
    "N01-the-blueprints": {
        "code": [("The packages", TF + "modules/entitlement/variables.tf"), ("The catalog", "lab/iga/access-catalog.json"),
                 ("Who gets each package", "lab/iga/birthright-rules.json"), ("The plan workflow", ".github/workflows/terraform-plan.yml"),
                 ("The apply workflow", ".github/workflows/terraform-apply.yml")],
        "test": [("Pipeline script tests", ".github/scripts/tests"), ("Entitlement tests", TF + "modules/entitlement/tests/governance.tftest.hcl")],
        "evidence": [("Capture log, row E01 (the first plan comment)", LOG)],
        "decision": [("ADR 0004: the pipeline signs in with no secret", ADR + "0004-pipeline-workload-identity-federation.md"),
                     ("ADR 0005: the risk of the apply identity", ADR + "0005-risk-acceptance-apply-identity-tier0.md")],
    },
    "N16-code-checks": {
        "code": [("The scanner self-test", "lab/pipelines/scanner-selftest/selftest.sh"), ("The test workflow", ".github/workflows/lab-tests.yml"),
                 ("The nightly drift check", ".github/workflows/config-drift.yml")],
        "test": [("Self-test tests", "lab/pipelines/scanner-selftest/tests")],
        "evidence": [("The Kubernetes role check run", EV + "k8s-rbac-lint/20261106T071006Z")],
        "decision": [("ADR 0026: each check is seen to fail", ADR + "0026-positive-controls-every-check-seen-to-fail.md"),
                     ("ADR 0021: drift detection", ADR + "0021-configuration-drift-detection.md")],
    },
    "N17-close-vscode-github": {
        "code": [("The Terraform", TF + "README.md"), ("Small examples", TF + "examples/README.md"), ("The workflows", ".github/workflows"),
                 ("How the pipeline works", "lab/pipelines/README.md")],
        "test": [("The Terraform tests", TF + "docs/tests.md")],
        "evidence": [("How the evidence folder works", EV + "README.md")],
        "decision": [("ADR 0004: the pipeline signs in with no secret", ADR + "0004-pipeline-workload-identity-federation.md")],
    },
    # ---- Migrations
    "N13-adfs-to-entra": {
        "code": [("The AD FS exercise", "lab/adfs/README.md"), ("The Entra app (Terraform)", TF + "modules/apps/claims_viewer.tf")],
        "test": [("AD FS tests", "lab/adfs/tests")],
        "evidence": [("The AD FS sign-ins (the cut-over did not run)", EV + "adfs-migration/20261107T0131Z")],
        "decision": [("ADR 0009: how AD FS is retired", ADR + "0009-adfs-to-entra-id-retirement-path.md")],
    },
    "N14-okta": {
        "code": [("The Okta apps (Terraform)", TF + "okta/clinic-apps.tf"), ("The migration code", "lab/okta-migration/README.md"), ("The tracker", "lab/okta-migration/tracker.md")],
        "test": [("Okta Terraform tests", TF + "okta/tests"), ("Migration tests", "lab/okta-migration/tests")],
        "evidence": [("The first run", EV + "okta-migration/20261107T010713Z"), log("E58, E184")],
        "decision": [("ADR 0022: Okta and Entra together, as code", ADR + "0022-okta-coexistence-as-code.md")],
        "runbook": [("Okta to Entra migration", "lab/docs/okta-migration-runbook.md")],
    },
    # ---- Chapters 25 to 35: prepared, not run (no evidence yet). Runbooks in demo/walkdown.
    "N25-identity-for-ai-agents": {
        "code": [("The agent runtime module", TF + "modules/agent-runtime/README.md"), ("The agent", "lab/agents/access-review-assistant/agent.mjs"),
                 ("Its workflow", ".github/workflows/agent-runtime.yml"), ("The alarm", "lab/kql/agent-graph-call-outside-scope.kql")],
        "test": [("Module tests (mocked)", TF + "modules/agent-runtime/tests"), ("Agent tests", "lab/agents/access-review-assistant/tests")],
        "decision": [("ADR 0040: the agent's first permission, runtime and end date", ADR + "0040-agent-identity-runtime-and-first-permission.md")],
        "runbook": [("Walk-down 25", "demo/walkdown/25-identity-for-ai-agents.md")],
    },
    "N26-a-passkey-on-a-phone": {
        "code": [("The CA002 gate", TF + "modules/admin-passkey-gate/README.md")],
        "test": [("Gate tests (no provider)", TF + "modules/admin-passkey-gate/tests")],
        "decision": [("ADR 0041: an Authenticator passkey for admins", ADR + "0041-authenticator-passkey-finishes-phishing-resistant-admin-sign-in.md")],
        "runbook": [("Walk-down 26", "demo/walkdown/26-a-passkey-on-a-phone.md")],
    },
    "N27-safe-account-recovery": {
        "code": [("The recovery role module", TF + "modules/helpdesk-recovery/README.md"), ("The ServiceNow check", "lab/servicenow/helpdesk-recovery/README.md"),
                 ("The pass tool", PS + "helpdesk/Invoke-RecoveryTap.ps1"), ("The alarm", "lab/kql/helpdesk-method-reset-outside-procedure.kql")],
        "test": [("Module tests (mocked)", TF + "modules/helpdesk-recovery/tests"), ("ServiceNow check tests", "lab/servicenow/helpdesk-recovery/tests"),
                 ("Pester", PS + "tests/Invoke-RecoveryTap.Tests.ps1")],
        "decision": [("ADR 0042: safe account recovery", ADR + "0042-safe-account-recovery-at-the-help-desk.md")],
        "runbook": [("Walk-down 27", "demo/walkdown/27-safe-account-recovery.md")],
    },
    "N28-guest-and-partner-access": {
        "code": [("The guest module (CA080)", TF + "modules/guest-partner-access/README.md"), ("The alarm", "lab/kql/guest-invited-outside-access-package.kql")],
        "test": [("Module tests (mocked)", TF + "modules/guest-partner-access/tests")],
        "decision": [("ADR 0043: guest and partner access", ADR + "0043-guest-and-partner-access.md")],
        "runbook": [("Walk-down 28", "demo/walkdown/28-guest-and-partner-access.md")],
    },
    "N29-access-between-applications": {
        "code": [("The app-to-app module", TF + "modules/app-to-app/README.md"), ("The API and its caller", "lab/apps/lab-results-api/README.md"),
                 ("The alarm", "lab/kql/api-token-unexpected-client.kql")],
        "test": [("Module tests (mocked)", TF + "modules/app-to-app/tests"), ("API tests", "lab/apps/lab-results-api/tests")],
        "decision": [("ADR 0044: access between applications", ADR + "0044-access-between-applications.md")],
        "runbook": [("Walk-down 29", "demo/walkdown/29-access-between-applications.md")],
    },
    "N30-openid-connect-grafana-and-aws": {
        "code": [("The Grafana app module", TF + "modules/oidc-grafana/README.md"), ("Grafana", "lab/oidc/grafana/README.md"), ("The AWS proof", "lab/oidc/aws/README.md")],
        "test": [("Module tests (mocked)", TF + "modules/oidc-grafana/tests"), ("The AWS proof test", "lab/oidc/aws/tests"),
                 ("The main-branch-only trust test", TF + "aws/tests/github_oidc_main_only.tftest.hcl")],
        "decision": [("ADR 0045: OpenID Connect twice", ADR + "0045-openid-connect-grafana-and-aws.md")],
        "runbook": [("Walk-down 30", "demo/walkdown/30-openid-connect-grafana-and-aws.md")],
    },
    "N31-a-real-pam-vault": {
        "code": [("The vault sign-in module", TF + "modules/pam-vault-sso/README.md"), ("The audit feed", "lab/pam/secret-server/README.md"),
                 ("The alarm", "lab/kql/pam-vault-emergency-access.kql")],
        "test": [("Module tests (mocked)", TF + "modules/pam-vault-sso/tests"), ("Audit feed tests", "lab/pam/secret-server/tests")],
        "decision": [("ADR 0050: Delinea Secret Server beside Key Vault and Bastion (Proposed)", ADR + "0050-delinea-secret-server-beside-key-vault-and-bastion.md")],
        "runbook": [("Walk-down 31", "demo/walkdown/31-a-real-pam-vault.md")],
    },
    "N32-device-health-as-a-gate": {
        "code": [("CA031", TF + "modules/admin-device-gate/README.md"), ("The compliance policy", TF + "intune/README.md"),
                 ("The alarm", "lab/kql/admin-signin-noncompliant-device.kql")],
        "test": [("Module tests (mocked)", TF + "modules/admin-device-gate/tests"), ("Intune root tests (mocked)", TF + "intune/tests")],
        "decision": [("ADR 0051: device health as a gate (Proposed)", ADR + "0051-device-health-as-a-gate.md")],
        "runbook": [("Walk-down 32", "demo/walkdown/32-device-health-as-a-gate.md")],
    },
    "N33-cost-guardrails-as-code": {
        "code": [("The Azure budget and tag policy", TF + "modules/cost-guardrails/README.md"), ("The AWS budget", TF + "modules/aws-budget/README.md"),
                 ("Spend by day", "lab/scripts/cost/README.md")],
        "test": [("Module tests (mocked)", TF + "modules/cost-guardrails/tests"), ("Spend-by-day tests", "lab/scripts/cost/tests")],
        "decision": [("ADR 0052: the money guard as code (Proposed)", ADR + "0052-cost-guardrails-as-code.md")],
        "runbook": [("Walk-down 33", "demo/walkdown/33-cost-guardrails-as-code.md")],
    },
    "N34-policy-guardrails-on": {
        "code": [("The guardrails", TF + "modules/azure-guardrails/README.md"), ("Their alerts", TF + "modules/policy-guardrail-alerts/README.md")],
        "test": [("The rollout, stage by stage (mocked)", TF + "modules/azure-guardrails/tests/rollout.tftest.hcl"),
                 ("Alert tests (mocked)", TF + "modules/policy-guardrail-alerts/tests")],
        "decision": [("ADR 0053: policy guardrails on (Proposed)", ADR + "0053-policy-guardrails-on.md")],
        "runbook": [("Walk-down 34", "demo/walkdown/34-policy-guardrails-on.md")],
    },
    "N35-the-tenants-settings-as-tests": {
        "code": [("The tenant tests", "lab/tenant-tests/README.md"), ("The workflow", ".github/workflows/tenant-tests.yml")],
        "test": [("Offline tests against fixtures", "lab/tenant-tests/tests")],
        "decision": [("ADR 0054: the tenant's settings as tests (Proposed)", ADR + "0054-tenant-settings-as-tests.md")],
        "runbook": [("Walk-down 35", "demo/walkdown/35-the-tenants-settings-as-tests.md")],
    },
}
