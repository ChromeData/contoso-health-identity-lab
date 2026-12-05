# Backlog: cloud engineering that touches identity (C01 to C08)

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Eight optional chapters. None is in the timed core run. Each has a decision record, code behind a flag that is off, mocked tests with a deliberately wrong case, and a runbook. Prices: Azure retail prices API (eastus2) and vendor pages, read 2026-12-05. Status words are the lab's own (ADR README, rules 1 and 3).

**Run together:** C06, then C07 (same module, C06's action group). C04 and D02 can both be on: D02's CRL is a reviewed exception to rules PS1 and PS2. C08 and core chapter 34 can both be on: C08's vault keeps purge protection.

| # | Chapter | What it shows | Why the hospital needs it | One session / bills while idle | Licence; trials cover it? | Hours | Must exist first | Status |
|---|---|---|---|---|---|---|---|---|
| [C01](C01-kubernetes-and-identity.md) | Kubernetes and identity | Entra groups give cluster access; cluster admin only after a PIM activation; workloads with no secret | The platform team must answer "who can kubectl, and how do we take it away?" | kind $0. AKS about $0.07 an hour, about $0.25 a session; node, disk, load balancer and IP bill while the cluster exists (control plane free on the Free tier) | PIM for Groups: Entra ID P2 or ID Governance. E5 trial: yes | 1.5 (+1 AKS) | Day 1, chapter 9 | kind path RAN · harness (12/12, synthetic ids); module BUILT |
| [C02](C02-databases-without-passwords.md) | Databases without passwords | Azure SQL that refuses every password; app by managed identity; DBA by PIM; the firewall from the operator IP in the pipeline config vault | Database passwords are the most common standing secret in a hospital | About $0.01 (free offer, a 5-minute container); nothing bills idle (AutoPause) | PIM: P2. E5 trial: yes. SQL Entra auth: no licence | 1.5 | Day 1, your IP in `tf-operator-ip-ranges` | BUILT |
| [C03](C03-a-third-cloud-federated.md) | A third cloud, federated | Google Cloud console sign-in with Entra; BigQuery roles by Entra group; pipeline with no key; state in the lab's state container | The analytics team works in Google Cloud and must sign in with the hospital's identity | $0 inside the Free Tier; nothing bills idle | Google: billing account required (**card**); Cloud Identity Free (domain TXT wait). Entra P2 for the PIM group: E5 trial | 2.5 + DNS wait | Day 1, the domain, **S1-S4 sign-ups**, the state container (RELINK-OKTA-AWS section 1) | BUILT |
| [C04](C04-rules-on-the-plan.md) | Rules on the plan | conftest refuses a plan that drops break-glass, adds standing privilege, or makes storage public; SBOM + signed provenance; the pipeline step ships as a patch | A bad access change is stopped before anyone applies it | $0 | None | 1.5 | Chapters 19, 20 | Rules RAN · harness (27/27 + positive control); workflow BUILT |
| [C05](C05-the-pipeline-on-gitlab-and-azure-devops.md) | The pipeline on GitLab and Azure DevOps | The plan job on two more CI systems, same no-secret sign-in to Azure | Hospital teams and vendors also run GitLab and Azure DevOps | $0 (GitLab Free 400 minutes; Azure DevOps free self-hosted job, an agent in WSL) | None. **Sign-ups:** GitLab.com account (phone or card check possible, $0), Azure DevOps organization | 3 | C04, bootstrap | GitLab rules job RAN · harness; rest BUILT; low value for its cost |
| [C06](C06-seeing-the-identity-system-work.md) | Seeing the identity system work | One workbook: hire to account, leaver to disabled, standing admins, reviews, real alarms; an alarm on a missed target | Managers run the identity service by numbers, not screenshots | About $0.02; $0.60 a month while 2 alerts exist | Provisioning logs export: P1. E5 trial: yes | 1.5 | Day 2, a hire and a leaver, a KPI snapshot; before C07 | BUILT |
| [C07](C07-measured-recovery.md) | Measured recovery | The six-day sync stall, drilled with the clock, with and without the new alarm | On-call needs a real "time to detect" for the sync pipe | About $1.20 (DC01 hours); $0.50 a month for the alert | P1 (E5 trial) | 5 (mostly waiting) | A DC day, chapters 1-2, after C06 | BUILT |
| [C08](C08-secrets-that-rotate-themselves.md) | Secrets that rotate themselves | Key Vault near-expiry event rotates an app secret; the old one survives a failed rotation; an alarm | A vendor app's client secret must not wait for a person to rotate it | About $0.05; $0.50 a month for the alert, cents for storage | None | 2.5 | Day 0, C06's action group | BUILT |

**What bills while idle:** C01 PATH B (AKS, delete it the same day) and the monthly log alerts of C06, C07, C08 ($0.50 each a month while they exist). The full list for all 25 chapters is in the [backlog README](README.md).

**Cards and waits:** C03 needs a Google billing account (card, identity and payment verification, an authorization hold) and a DNS wait for the domain. C05 needs GitLab.com and Azure DevOps accounts; GitLab may ask for a phone or card check at no charge; Azure DevOps runs on the free self-hosted job by default (the hosted job needs billing linked and, for a new organization, maybe a request form). Everything else uses the Azure pay-as-you-go subscription and the E5 trial of the walk-down.

## Scope choices

- **Kept as eight chapters.** C06 (workbook) and C07 (drill) share one Terraform module (`modules/identity-kpi-monitoring`), but they are two stories for two audiences (a manager and an on-call engineer), so they stay two chapters, run one after the other.
- **C04 holds the supply-chain basics.** The lab already pins every action by SHA; C04 adds a test that keeps it true, SHA-256-pinned tools, an SBOM and attestations.
- **Cloud posture scanning** is covered by the existing Checkov gate (ADR 0026) and C04's rules; no new chapter.
- **Not made:** the cross-cloud data migration and the data lake. They are data engineering, not identity; the second repo keeps them (archived labs 17 and 18).
- **Reused from the second repo (PAM-Cloud-Labs, read only):** C05 takes the `extends` template layout and the three-system comparison of `archive/lab-15-pipeline-ports`; C07 takes the drill method of `archive/lab-19-observability-and-posture`; C08 takes the idea of `archive/lab-16-gcp-secrets-rotation` (rotation with the old credential still valid) onto real Azure services. Each ADR names its origin.

## Ranking (value to the hospital's identity programme)

1. **C04 Rules on the plan.** $0, an hour and a half, and identity controls as code that stop a bad change. Strongest per hour.
2. **C08 Secrets that rotate themselves.** Non-human identity and rotation are core privileged-access work; it compares honestly with a password manager.
3. **C01 Kubernetes and identity.** The kind path is free and already ran as a harness; the PIM activation on a cluster shows well.
4. **C03 A third cloud, federated.** High value, but a card and a DNS wait.
5. **C02 Databases without passwords.** Short, nearly free, and a clean "no password exists" proof.
6. **C07 Measured recovery.** A real number for "time to detect", but five hours on a DC day.
7. **C06 The KPI workbook.** Valuable to a manager; less hands-on identity work.
8. **C05 GitLab and Azure DevOps.** Breadth, two more sign-ups, and the plan job only.
