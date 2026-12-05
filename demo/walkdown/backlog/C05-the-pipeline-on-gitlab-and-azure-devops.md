# C05. The same pipeline on GitLab CI and Azure DevOps

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Backlog · 3 h · $0 (free tiers) · **needs a GitLab.com account and an Azure DevOps organization** · **low value for its cost: two sign-ups for the plan job only; run it last** (README, "Do last")

## Ticket (open it first)

- **Summary:** C05: the plan job on GitLab CI and Azure DevOps signs in to Azure with no stored secret
- **Priority:** Low
- **Request:** Mirror the repository to GitLab and Azure DevOps. Run the plan job on each with workload identity federation to the existing read-only PLAN app. Apply stays on GitHub (ADR 0024).
- **Done when:** A GitLab merge request and an Azure DevOps pull request each show a plan and the rules' result; a GitLab job from another project is refused by Entra.

## Must already exist

C04 (the rules). Bootstrap applied (the PLAN app). Chapter 21.

**Sign-ups (you do these):**

| # | Sign-up | Card? | Wait |
|---|---|---|---|
| S1 | GitLab.com Free account; group `contoso-health`, project `identity-lab` (import from GitHub, private) | No card for the plan. GitLab may ask for phone or card verification by risk score, at no charge (GitLab Docs, "Identity verification"). | Minutes |
| S2 | Azure DevOps organization at dev.azure.com, signed in as the tenant's admin; project `contoso-identity-lab`; Repos > Import from GitHub | No | Minutes |
| S3 | Optional. Azure DevOps > Organization settings > Billing > link the lab's Azure subscription (the free Microsoft-hosted job: 1,800 minutes a month). New organizations have also had to send a request form and wait several business days; check on the day. **Default without it:** the free self-hosted job (granted automatically), step 9a | Uses the Azure subscription's card; the grant itself is $0 | Up to 30 minutes, or days if a form is needed |

## Steps

1. [PC] S1 to S3. GitLab: Settings > General shows the project id (a number). **LIVE**
2. [PC, WSL] Bootstrap (by hand, as in chapter 21): `enable_gitlab_plan = true`, `gitlab_project_path = "contoso-health/identity-lab"`, `gitlab_project_id = "<id>"`. Apply. → One flexible federated credential on the PLAN app. If the apply refuses the flexible credential, create it with the `az rest` call on Learn's "Flexible federated identity credentials" page and import it. **LIVE**
3. [PC] GitLab project > Settings > CI/CD > Variables (not masked, not secret, they are ids): `AZURE_PLAN_CLIENT_ID`, `AZURE_TENANT_ID`, `ARM_SUBSCRIPTION_ID`, `TFSTATE_RG`, `TFSTATE_STORAGE_ACCOUNT`. Settings > Merge requests > "Pipelines must succeed". **LIVE**
4. [PC] Copy `lab/pipelines/ports/gitlab/.gitlab-ci.yml` to the project root; open a merge request. → `checks:terraform`, `checks:rules`, then `plan` green. **LIVE**
5. [PC] Open the `plan` job log. → No secret printed; `conftest` "N tests, N passed". **LIVE**
6. [PC] Fork the GitLab project into your user namespace and run its pipeline. → `plan` fails at sign-in (AADSTS700213 "No matching federated identity record" or similar): the project id does not match. **LIVE**
7. [PC] Azure DevOps > Project settings > Service connections > New > Azure Resource Manager > Identity type "App registration or managed identity (manual)", credential "Workload identity federation", name `sc-contoso-plan`. Copy the Issuer and Subject identifier it shows. (check on the day: the menu names) **LIVE**
8. [PC] Bootstrap: `enable_ado_plan = true`, `ado_issuer`, `ado_plan_subject` from step 7. Apply. Back in Azure DevOps, enter the PLAN app's client id and tenant id, Verify and save. **LIVE**
9a. [PC, WSL] The self-hosted agent (the pipeline file sets `selfHostedPool: Default`): Organization settings > Agent pools > Default > New agent > Linux, and follow that page in WSL (download, `./config.sh`, `./run.sh`). `config.sh` asks for a personal access token: scope Agent Pools (Read & manage), 1-day expiry; revoke it after the agent registers. The agent runs this repository's pipeline on your PC, so only you push to the Azure Repos copy. It needs the az CLI, python3, curl and unzip (WSL has them). If S3's hosted job is granted, set `selfHostedPool: ""` instead. **LIVE**
9. [PC] Azure DevOps: Pipelines > New > Azure Repos Git > existing YAML `lab/pipelines/ports/azure-devops/azure-pipelines.yml`. Library variables `TFSTATE_RG`, `TFSTATE_STORAGE_ACCOUNT`. Repos > Branches > main > Branch policies > Build validation: this pipeline, required. **LIVE**
10. [PC] Open a pull request in Azure Repos. → Stages `checks` and `plan` green; `apply` absent (applyEnabled false). **LIVE**

## Say this (in your own words)

- Three CI systems, one read-only identity, no secret on any of them; only the trusted subjects differ. (ADR 0084)
- On GitLab the trust names the project and its id; on Azure DevOps it names the service connection, so branch rules are a separate check. (ADR 0084, archived lab 15 COMPARISON)
- Apply stays on one system on purpose: one write path, one kill switch. (ADR 0024)

## How long, what it costs

3 h. GitLab Free: 400 compute minutes a month on GitLab's runners; one plan run is a few minutes. Azure DevOps: one free self-hosted job with no limit (the default here); or one free Microsoft-hosted job (60 minutes a run, 1,800 minutes a month) once billing is linked and, for a new organization, possibly a request form. Azure: plan reads only, no new resource. Nothing bills while idle.

## If it goes wrong

- GitLab `plan`: "AADSTS70021 No matching federated identity record": the `aud` must be `api://AzureADTokenExchange`, and the project path and id must match exactly.
- Azure DevOps: "No hosted parallelism has been purchased or granted": the hosted job is not granted (S3 not done, the request form pending, or less than 30 minutes). Use the self-hosted agent (pool `Default`); do not wait on camera.
- Azure DevOps sign-in expires in a long plan: switch the providers to the service-connection mode (ADR 0084, check the provider pages on the day).

## Undo and stop all billing

Bootstrap: all C05 flags `false`, apply (the credentials go). Delete the GitLab project and the Azure DevOps project; unlink billing in Azure DevOps (Organization settings > Billing) if you linked it. Stop the WSL agent and remove it (`./config.sh remove`), and delete its folder. No Azure resource was made.
