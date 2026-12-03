# Bootstrap from this Windows PC (fallback)

**The main path is the Mac** (it still exists, 2026-12-03). Use this page only if the Mac is not available on Day 0.
Checked offline on 2026-12-03 on this PC: Windows 11, PowerShell 7, Git Bash, WSL Ubuntu 24.04 with Docker. No sign-in was made.

## Step by step

| Step | Where it runs | Change needed |
|---|---|---|
| Sign-ups in [`SIGNUP-KIT.md`](../../lab/setup/SIGNUP-KIT.md) (browser) | This PC, as is | None. |
| `lab/setup/signup-assist` (`npm run setup`, `npm run microsoft` …) | This PC (Node in `C:\nvm4w`), as is | Its `osascript` calls (hide or show the browser) fail with no error on Windows: the window stays visible. `servicenow-instance.mjs` reads the Mac Keychain: not needed, `dev467702` exists. |
| `lab/setup/after-signup.sh` steps A to F | **WSL** | **Fixed on this branch:** scripts now check out with LF (`.gitattributes`); before, WSL bash stopped at line 24. A `handback.env` saved in Notepad (CRLF) is now read correctly. Tested: the dry run prints steps A to F. |
| Step A `az login --use-device-code` | WSL | Works with no browser in WSL. It stops working once CA010 is enforced (Day 9): do every bootstrap re-run before that, or use the CA010 exception group. |
| Step B `envs/bootstrap` apply | WSL | Set `TERRAFORM_BIN` to Terraform 1.16.5 (WSL has 1.9.8; CI and the lock files use 1.16.5). |
| Step C GitHub variables and `prod` | WSL | `gh` must be signed in as **the owner**: step C makes the `gh` account the `prod` reviewer, and the bot cannot set variables. The owner signs in himself (`gh auth login`); never the bot here. The same is true on the Mac. |
| Step D tfvars, step E Okta root | WSL | Step E needs `OKTA_API_TOKEN` exported. The token is in Credential Manager; on the Mac it is the Keychain item `contoso-lab-okta-token`. Read it into the shell, never into a file. |
| Step F AWS | WSL | `aws` 2.36 is in `~/.local/bin`. The `idlab-admin` SSO profile and the AWS root login are on the Mac only. |
| `lab/setup/tenant-human-steps.sh` (E05) | WSL | Fixed the same way (CRLF `handback.env`). |
| `lab/setup/merge_tfvars.py` | WSL or Windows Python | None. Tested: 20 of 20 tests pass in WSL. |
| DC01 build `lab/scripts/dc/run-on-dc.py` | **Mac only** | It reads passwords from the Mac Keychain. Not ported. |
| Post-apply PowerShell (`lab/scripts/powershell/post-apply/`) | Windows PowerShell 7 | `Microsoft.Graph.Authentication` 2.37.0 is present. Add `Microsoft.Graph.Users` (4 scripts import it). |

## Tools to install (prefer WSL)

| Tool | Where | How |
|---|---|---|
| Azure CLI `az` | WSL | Microsoft's apt repository ("Install the Azure CLI on Linux", Ubuntu). Then `az extension add --name log-analytics` for chapter 17. |
| GitHub CLI `gh` | WSL | GitHub's apt repository. |
| Terraform 1.16.5 | WSL | The release zip from releases.hashicorp.com; check its SHA-256 against the `SHA256SUMS` file; put it at `~/.local/bin/terraform-1.16.5`; `export TERRAFORM_BIN=~/.local/bin/terraform-1.16.5`. |
| `session-manager-plugin` | WSL | AWS's Ubuntu package, for chapter 12. |
| `jq`, `python3`, `aws`, `docker`, `kind`, `kubectl` | WSL | Already there. |
| `Microsoft.Graph.Users` | Windows PowerShell 7 | `Install-Module Microsoft.Graph.Users -Scope CurrentUser`. |

## Only on the Mac today (from the project notes)

The domain registrar login (Porkbun) and the AWS root login; the AWS `idlab-admin` SSO profile; the local state of the `okta/` and `aws/` roots; OrangeHRM; the Splunk live-feed LaunchAgent; the Mac cockpit (`demo/recording`, OBS, Swift tools); the DC build passwords in the Keychain. The bot key and the old tenant's logins are also on this PC (Credential Manager, since 2026-11-15/16).

## Made fresh for the new tenant

The tenant and `admin@`; the Azure subscription; the state account (new `LAB_SUFFIX`); the PLAN, APPLY, HR-SYNC and EVIDENCE apps and their federated credentials; the pipeline config vault and its five values; the GitHub repo variables (step C overwrites them); the lab operator certificate and `envs/operator`; passkeys for every `adm-` account and the two break-glass accounts; the custom domain verification; the Okta identity provider target and its client secret; the AWS identity source metadata and a new SCIM token; the ServiceNow SAML record; the drift baseline; the Teams SOC team; new Credential Manager items for each new secret (`contoso-lab:<service>:<account>`). The old ones still name the old tenant: overwrite them, do not mix them.
