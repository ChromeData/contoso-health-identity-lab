# The lab: what is in each folder

This page is the index of `lab/`. The [walkthrough](../README.md) shows the lab in operation, one chapter at a time.
Each chapter page has links to the code, the test, the evidence and the decision behind it.

## Platform code

The code that makes the tenant, and the pipeline that applies it.

| Folder | What it holds |
|---|---|
| [`terraform/`](terraform/README.md) | The identity platform as Terraform: 14 modules, 3 environments, mocked tests. The 24 modules for chapters 25 to 35 and the backlog, and the Terraform of the review fixes, arrives with the Terraform pull request on Day 0. |
| [`pipelines/`](pipelines/README.md) | How GitHub Actions plans, gates and applies each change, with no stored secret. The workflows are in [`.github/workflows/`](../.github/workflows/). |
| [`scripts/`](scripts/README.md) | PowerShell and shell scripts: joiner, mover and leaver, the domain controller, the monitoring feeds and the evidence pack. |
| [`config-baseline/`](config-baseline/README.md) | The committed baseline of the tenant, and the permitted exceptions. The nightly drift check reads it. |
| [`setup/`](setup/SIGNUP-KIT.md) | The sign-ups that a person does one time, and the scripts that follow them. |

## Detect and respond

| Folder | What it holds |
|---|---|
| [`kql/`](kql/README.md) | The detections, one `.kql` file each. Terraform deploys them to Microsoft Sentinel. |
| [`monitoring/`](monitoring/) | The two playbooks (notify, contain) and the [test harness](monitoring/kusto-harness/README.md) for the KQL rules. |
| [`splunk/`](splunk/README.md) | The second SIEM: the same rules in SPL, in a local container. |

## Systems around Entra

Each folder is one system or one exercise. Each has its own status line.

| Folder | What it holds |
|---|---|
| [`hris/`](hris/README.md) | ServiceNow HR Service Delivery, the HR system (OrangeHRM as a fallback), and its connector to Entra inbound provisioning. |
| [`servicenow/`](servicenow/README.md) | The help desk: access requests, the IAM queue and the leaver task. |
| [`iga/`](iga/README.md) | Birthright rules, separation-of-duties rules and the review numbers. |
| [`pam/`](pam/README.md) | The earlier PAM build (Vault, Guacamole) and midPoint for IGA, in Docker. ADR 0036 replaced the PAM part with Key Vault, Bastion, LAPS and EPM. No current chapter uses it. It stays until the Delinea Secret Server chapter runs. |
| [`bastion/`](bastion/README.md) | Recorded admin sessions with Azure Bastion. |
| [`secrets/state-leak/`](secrets/state-leak/README.md) | The test that shows a password in the Terraform state, and the read that leaves none. |
| [`k8s/`](k8s/README.md) | A Kubernetes workload that gets its secret with no stored secret. |
| [`adfs/`](adfs/README.md) | The move of one app from AD FS to Entra. |
| [`okta-migration/`](okta-migration/README.md) | The move of the clinic's apps from Okta to Entra. |

## Chapters 25 to 35 and the backlog (prepared, not run)

Built and tested with mocks on 2026-12-05. Nothing here ran in a tenant. Their Terraform arrives with the Terraform pull request on Day 0. Backlog chapters: [`demo/walkdown/backlog`](../demo/walkdown/backlog/README.md).

| Folder | What it holds |
|---|---|
| `agents/` | The AI agent of chapter 25 and its tests. |
| [`apps/`](apps/lab-results-api/README.md) | The API and its caller for chapter 29 (app-to-app access with no user). |
| `oidc/` | Chapter 30: [Grafana](oidc/grafana/README.md) signed in through Entra, and the [AWS proof](oidc/aws/README.md) of a workload with no key. |
| [`tenant-tests/`](tenant-tests/README.md) | Chapter 35: the tenant's settings as tests (Maester and the lab's own checks). |
| [`policy/`](policy/README.md) | Backlog C04: rules on the Terraform plan (OPA, conftest). |
| `sql/` | Backlog C02: [a database with no passwords](sql/passwordless/README.md). |
| `external-id/` | Backlog D01: the patient portal app for External ID. |
| [`scim-endpoint/`](scim-endpoint/README.md) | Backlog D05: the lab's own SCIM endpoint. |
| [`bloodhound/`](bloodhound/README.md) | Backlog D09: BloodHound CE for the attack-path review. |

Other new parts sit in folders above: `pam/secret-server/` (chapter 31), `scripts/cost/` (33), `servicenow/helpdesk-recovery/` (27), `scripts/network/` (backlog N), `k8s/entra-oidc/` (C01), `monitoring/drills/` (C07), `secrets/rotation/` (C08), `pipelines/ports/` (C05).

## Proof and decisions

| Folder | What it holds |
|---|---|
| [`evidence/`](evidence/README.md) | Hashed run records: what each run did, with a SHA-256 list. This is the largest folder. |
| [`docs/`](docs/README.md) | The decision records, the runbooks, the standards, the threat model and the risk register. |

## Where to start

- To see results and limits of the first run: [`docs/platform-details.md`](docs/platform-details.md).
- To see how changes are reviewed today: [`docs/assurance.md`](docs/assurance.md).
- To see the planned rebuild: [`../demo/walkdown/README.md`](../demo/walkdown/README.md).
- To read the Terraform: [`terraform/README.md`](terraform/README.md), then one module, for example [`modules/keyvault`](terraform/modules/keyvault/README.md).
- To see why a design was chosen: [`docs/adr/README.md`](docs/adr/README.md).
- To see what stands in for a production system: [`docs/STAND-INS.md`](docs/STAND-INS.md).
