# Build the lab from this PC

The Mac is gone from the plan (2026-12-03). This PC does every step: **WSL Ubuntu** runs the bootstrap, Terraform, `az`, `aws`, `gh` and the lab's scripts; **Windows** runs the browser, VS Code, OBS, the hidden recorder and Credential Manager. Checked offline on 2026-12-03. No sign-in was made.

## 1. Set up once (Before the clock, tasks B9, B12, B15, B16)

1. WSL: clone the repo to `~/contoso-health-identity-lab` (LF line ends; the Windows clone has CRLF, and two tests fail there for that reason only).
2. WSL: `bash lab/setup/install-wsl-tools.sh`. It installs into `~/.local` with no `sudo`, checks each download's SHA-256, and records the versions in `~/.local/share/contoso-lab/tools.txt`. `~/.bashrc` sets `TERRAFORM_BIN` to the pinned Terraform (the older `terraform` 1.9.8 in `~/.local/bin` stays for the training packs).
3. WSL: copy the id files (no secret) to the WSL home: `mkdir -p ~/.contoso-operator && cp /mnt/c/Users/<your Windows user name>/.contoso-operator/bot.env ~/.contoso-operator/`. Keep the operator's session files in the WSL home, not on `/mnt/c` (file modes do not hold there).
4. WSL: `bash lab/setup/rehearse-offline.sh`.

Installed and recorded on 2026-12-03:

| Tool | Version | Why |
|---|---|---|
| Terraform | 1.16.5 | the pipeline's version and the lock files' |
| GitHub CLI `gh` | 2.103.3 | bootstrap step C, `bot-gh` |
| Azure CLI `az` | 2.91.0 | bootstrap steps A to C, DC build, Splunk ingest |
| AWS CLI v2 | 2.36.24 | the `aws/` root, Identity Center |
| Session Manager plugin | 1.2.896.0 | chapter 12 |
| PowerShell | 7.7.0 | post-apply scripts, Pester |
| Pester, PSScriptAnalyzer | 5.7.1, 1.25.0 | `lab-tests.yml` pins |
| Microsoft Graph modules (9) | 2.41.2 | `lab-tests.yml` pins |
| Node.js | 24.22.0 | the sign-in, Okta and HR tools |
| terraform-docs | 0.25.1 (added 2026-12-05; run the install again) | `module-docs.sh`, chapter 19 |
| `jq`, `python3`, `docker`, `kind`, `kubectl` | 1.7, 3.12.3, as installed | already there |

One system fix was needed: WSL's `systemd=true` had dropped the Windows interop registration, so WSL could not start `python.exe`. It is restored for good in `/usr/lib/binfmt.d/WSLInterop.conf` (the WSL default behaviour).

## 2. Secrets: Credential Manager, through the Keychain port

The scripts were written for the macOS Keychain (`security`). On this PC they now use `lab/scripts/demo/signin/keychain_shim.py`, which answers the same three calls from Credential Manager (items named `contoso-lab:<service>:<account>`), in Windows Python or from WSL. A Mac still uses `security`.

| Script | What it reads or writes |
|---|---|
| `lab/scripts/dc/run-on-dc.py` | `keychain:<service>` secrets for the DC build (`contoso-lab-cloudsync`, `contoso-lab-dc01-admin`) |
| `lab/scripts/dc/rotate-build-admin.py`, `rotate-tier-admin.py` | the DC admin and tier-admin passwords |
| `lab/scripts/operator/new-operator-cert.sh`, `lab-signin.sh` (so also `op`) | the operator key `contoso-lab-operator-key` |
| `lab/setup/after-signup.sh` | the Okta token `contoso-lab-okta-token` |
| `lab/scripts/break-glass/rotate-password.sh` | the break-glass passwords |
| `lab/servicenow/snlib.py` | the ServiceNow admin password; set `SN_KEYCHAIN_SERVICE=contoso-lab-servicenow-admin-dev467702` and `SN_INSTANCE_URL=https://dev467702.service-now.com` |
| `lab/scripts/operator/github-bot/bot-gh`, `lab/scripts/demo/close-build-noise.sh` | the bot key, the ServiceNow Sentinel password |
| `lab/okta-migration/*.mjs`, `lab/terraform/okta/trust-claims.mjs` | the Okta token (`store.mjs` `readSecret`) |

Tests: `test_keychain_shim.py` (11, one of them a real Credential Manager round trip with a throwaway item), `test_keychain_port.py`, `keychain-sh.test.sh`, `store.test.mjs`. All pass on this PC, in Windows Python and in WSL.

**Store a new value for the new tenant** (the old items still hold the old tenant's values): delete first, then write, so a read never finds the old account's item.
`python3 -I lab/scripts/demo/signin/keychain_shim.py delete-generic-password -s contoso-lab-dc01-admin`, then
`terraform -chdir=lab/terraform/envs/dev output -raw dc_admin_password | python.exe -I "$(wslpath -w lab/scripts/demo/signin/wincred.py)" write contoso-lab-dc01-admin contosoadmin`.

Not ported (not on the walk-down path): `lab/hris/orangehrm/*` (HR moves to ServiceNow), the Splunk live-feed LaunchAgent (`preflight.sh` now says so and points at the on-demand ingest), `lab/scripts/dc/tier-test/tier2-device.py`, `lab/adfs/connect-health/*`, `lab/setup/signup-assist/live.mjs` and `servicenow-instance.mjs`, the old Mac cockpit under `demo/recording` (the Windows recorder replaces it).

## 3. Offline rehearsal result (2026-12-03, `rehearse-offline.sh`)

PASS: tools at their pinned versions; `after-signup.sh --help`; its dry run (steps A to F print, nothing runs); `terraform fmt`; `init -backend=false`, `validate` and the mocked tests of `envs/bootstrap`, `envs/dev`, `envs/operator`, `okta` and `aws`; the merge, Keychain, DC rotation, Cloud Sync, break-glass, pipeline-config, scanner, ServiceNow and KQL harness tests. Pester + PSScriptAnalyzer (lab suite): 1,459 passed, 0 failed, 23 skipped. **32 of 34 steps passed** in the Windows clone.
FAIL in the Windows clone only: the plain-English summary tests (the bot-gh test reads a worktree path that WSL git cannot follow) and the HR connector test (the shipped CSV has CRLF in a Windows checkout). Both pass in a WSL clone (step 1.1).

## 4. Not rehearsed: each needs a sign-in

Find these on Day 0 or later, not before:

- The sign-ups (E5, Governance, Azure pay-as-you-go) and the Porkbun DNS record.
- `az login` and every real step of `after-signup.sh --yes` (state account, bootstrap apply, admin consent, Key Vault writes), and `gh auth login` as you for step C.
- `bot-gh` exchanging its key for a GitHub token (the key read is tested; the exchange is not).
- `envs/operator` apply and `lab-signin.sh` signing in as the operator (the key store is tested; the sign-in is not).
- Every `terraform plan` or `apply` against a real backend; the `okta/` and `aws/` imports ([RELINK-OKTA-AWS](RELINK-OKTA-AWS.md)).
- The DC build through `az vm run-command` and `run-on-dc.py`.
- `aws sso login` (the `idlab-labadmin` profile, made in WSL, works only during a PIM-AWS-Lab-Admins activation; `idlab-admin` was deleted, E98), the AWS identity source switch (root, by hand, after B17), the SCIM token.
- The post-apply PowerShell against Graph (only the Pester mocks ran).
- ServiceNow REST: basic auth answered 401 on `dev467702` before; cause not found.
- The Azure and AWS budgets, passkey registration for the new `adm-` accounts, the Teams connection, the hidden recorder against the new tenant.

## 5. What the Mac took with it

| Item | State |
|---|---|
| `okta/` and `aws/` Terraform state, and their `terraform.tfvars` | **Lost.** Re-link by import: [RELINK-OKTA-AWS](RELINK-OKTA-AWS.md). |
| 11 uncommitted files in the Mac clone | **Lost**, contents unknown. That clone's `main` was at `787fd99` (2026-11-08), 3 weeks behind `origin/main`. |
| Branch **detections/dormant-admin-and-vault-bulk-read** | On `origin` (9693269). Its work is in `main` (#214: the two rules, their cases and SPL twins; the "a skipped case is not a pass" fix). |
| Branches **demo/hr-feed-actions**, **demo/plain-english-summaries**, **finish/slice4b-passkeys**, **demo/aws-to-cloud-engineers** | Not on `origin`. Their work is in `main` by squash: `hr-feed.yml`, `reset-demo-hire.sh`, the HR-SYNC identity, `plain-plan.py`, the drill runbook step, `patient-portal.tf`. |
| Branch **demo/aws-to-cloud-engineers-live** (4f32e20, "supporting docs, tests and wiring") | Not on `origin`. The AWS-to-cloud-engineers change was merged and then reverted on purpose (#200/#202, #204/#206); chapter 19 makes it again. Any part of 4f32e20 not in #204 is **lost**; it cannot be checked. |
| The Mac's `handback.env` values | Old tenant's ids; replaced on Day 0. |
| The Splunk container on the Mac | Not needed: Splunk runs in WSL. |

## 6. Made fresh for the new tenant

The tenant and `admin@`; the Azure subscription; the state account (new `LAB_SUFFIX`); the PLAN, APPLY, HR-SYNC and EVIDENCE apps; the pipeline config vault and its five values; the GitHub repo variables (step C overwrites them); the lab operator certificate and `envs/operator` config; passkeys for every `adm-` account and both break-glass accounts; the custom domain verification; the Okta identity provider target and its client secret; the AWS OIDC provider for the operator, the identity source metadata and a new SCIM token; the ServiceNow SAML record; the drift baseline; the Teams SOC team; the `CLOUDSYNC_SP` and `HR_SP` ids `preflight.sh` reads; a new Credential Manager value for each secret above.
