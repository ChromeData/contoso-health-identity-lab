# 31. A real PAM vault, signed in through Entra

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Day 5 evening (sign-up) · Day 6 (part 1, 3 h) · Day 11 (part 2, 3 h, DC01 on, one Bastion hour) · Day 14 (part 3, 1 h) · cost: $0.46 (Delinea trial $0; DC01 hours from the planned DC days; the Day 11 Bastion hour $0.45; the engine's traffic $0.01)

Status: built and tested with mocks, not run in a tenant ([ADR 0050](../../lab/docs/adr/0050-delinea-secret-server-beside-key-vault-and-bastion.md)).

## Ticket (open it first)

- **Summary:** Ch31: Delinea Secret Server as the hospital's vault, signed in through Entra, Tier-0 passwords checked out with approval
- **Priority:** High
- **Request:** Sign in to the vault through Entra (SAML). Take the Tier-0 AD accounts into the vault, rotate them, check one out with approval, and use it on DC01. Run the vault's emergency drill. Send the vault audit to Sentinel.
- **Done when:** A role member signs in and a non-member is refused; a rotation and an approved check-out are in the vault audit; a DC01 logon outside a check-out raises an incident and one inside does not; the emergency drill raises an incident.

## Must already exist

Chapters 7, 8, 9 and 16. For part 2: the accounts `tier0-admin-01/02` and the vault's reconcile account `svc-vault-rotator` (chapter 2 step 2 makes them with `VaultAccounts=tier0-only`). The two Tier-0 passwords are random and stored nowhere. `svc-vault-rotator` holds Reset Password on AdminSDHolder; its password is in Key Vault only. `t0-adm-01` (chapter 11) for the Bastion session. DC01 started. `tier0-logon-without-checkout` removed from `itdr_exclude_rules` (PR). Two `adm-` users in the new tenant for user and approver. Delinea trial sign-up done Day 5 evening ([RUN-PLAN-additions](RUN-PLAN-additions.md)); the welcome email can take time ("after a trial is approved", Delinea Platform quick start).

In the lab one person plays requester and approver with two accounts. In production the vault's approver group holds other people, so the approval is independent.

## Steps

Names marked (check) are not in Delinea's public docs. Confirm them on screen first.

### Part 1 (Day 6, no DC01)

1. [PC] Welcome email: note the host name and the domain (`*.delinea.app` = Platform, `*.secretservercloud.com` = Secret Server Cloud). Sign in once with the local admin it gives. Turn on MFA for it. This account is the vault's emergency account: never SSO. **LIVE**
2. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-31-vault-sso`: `enable_pam_vault_sso = true`, `pam_vault_host_name`, `pam_vault_sp_variant`, the four role groups. → Plan: 1 app, 4 roles, 4 assignments, 1 claims policy. **LIVE**
3. [PC] Entra > Enterprise apps > Contoso PAM Vault > Single sign-on. → Identifier and reply URL equal `terraform output pam_vault_saml_settings`. Download Federation Metadata XML. **LIVE**
4. [PC] Delinea Platform: Settings > Federation providers > Add Provider > SAML; upload the XML; map `nameidentifier` → sub, `upn`, `emailaddress`, `name`; Status Enabled. Secret Server Cloud instead: Identity Providers > Import IDP from XML Metadata. → Saved. **LIVE**
5. [PC] Private window, `adm-` user in the `Vault.User` group: open the vault URL. → Signed in with no vault password. A user in no group: → Entra error AADSTS50105. **LIVE**
6. [PC] Vault: folders `Tier0` (Require Approval for Access, approver group) and `Break-glass`. Unlimited Vault Access needs "Administer Configuration Unlimited Admin": give it only to the step-1 account. Make one test secret; check it out and in; export its audit as JSON. [PC, WSL] `ss_audit_feed.py build --input audit.json`: fix the names in `feed-config.json`, set `"confirmed": true`. PR with that file and `vault_feed_v2_columns = true` in `lab.tfvars` (the feed's rows carry `Ticket`, and the emergency rule of step 14 reads it). → The plan adds three columns to `VaultCheckout_CL`. **LIVE**

### Part 2 (Day 11, DC01 on)

Steps 7 and 8 need no DC01 desktop: do them before Bastion is up. Steps 9 to 12 share ONE Bastion hour.

7. [PC] As `adm-ava.lin`: activate Key Vault Secrets Officer, with approval ([10](10-admin-passwords-and-recorded-sessions.md) step 2). Azure portal > `kv-idlab-<suffix>` > Secrets > `svc-vault-rotator` > Show Secret Value. Off camera, paste it into a new vault secret: template Active Directory Account, `corp\svc-vault-rotator`, folder `Tier0`. Deactivate the role. Then add the domain `corp.contosohealthlab.com` with that secret as its account (Discovery (check)). → Saved. Never show the value. **LIVE (hide the value)**
8. [PC] Vault: New Secret > Active Directory Account for `tier0-admin-01` and `-02`, folder `Tier0`, password: any long random value (nobody knows the real one). Remote Password Changing: the privileged (reconcile) account is the `svc-vault-rotator` secret (check). Require Check Out on, change password on check-in. → Two secrets; heartbeat fails until step 10. **LIVE**
9. [PC, WSL] `lab/scripts/operator/op bash lab/bastion/capture.sh up`. Start a timer. Activate the Bastion roles as in [10](10-admin-passwords-and-recorded-sessions.md) step 7. Bastion to DC01 as `t0-adm-01` (Credential Manager `contoso-lab-ad-t0-adm-01`). On DC01: Edge > the vault URL > sign in as the step-1 account (password and MFA code). Administration > Distributed Engine (check) > download the engine, run `setup.exe` as administrator. Sign out of the vault. [PC] Vault: approve the engine. → Engine "Online". **LIVE**
10. [PC] Vault: on both Tier-0 secrets, Change Password Now (check). → The engine resets each password with `svc-vault-rotator`; heartbeat green; the new password is in the history. **LIVE**
11. [PC] As the user: Request access to `tier0-admin-01`, with "KAN-31" in the comment. As the approver: approve 1 h. Check out. In Bastion, sign out `t0-adm-01`; connect again as `tier0-admin-01` with the checked-out password; `whoami`; sign out. Check in. → Password changed after check-in. **LIVE**
12. [PC] Same Bastion hour: log on to DC01 as `tier0-admin-02` with NO check-out (you read its password as the vault admin: that read is audited too). Sign out. `capture.sh down`. Stop the timer. Export the audit and run `ss_audit_feed.py send --input audit.json --yes`. → Sentinel: "Tier-0 logon on DC01 without a check-out" for `-02` only, after about 15 minutes. **LIVE**

If minute 40 of the Bastion hour comes before step 12: in step 11, skip the DC01 logon as `tier0-admin-01` (keep the request, approval, check-out and check-in: the rotation on check-in still shows), do step 12, then `capture.sh down`. A second Bastion hour takes the money sum over $30 (RUN-PLAN).

### Part 3 (Day 14, no DC01)

13. [PC, WSL] Vault: export the full audit as JSON. `python3 lab/pam/secret-server/ss_audit_feed.py send --input audit.json --yes`. → Rows in `VaultCheckout_CL`: check-outs, check-ins, the rotations. **LIVE**
14. [PC] PR flow, branch `kan-31-vault-alarm`: `enable_pam_vault_emergency_rule = true`, and `enable_identity_additions_detections = true` if chapter 25 has not turned it on yet. → The plan adds one Sentinel rule, "PAM vault emergency mode was turned on". Sentinel accepts it because step 13's rows exist. **LIVE**
15. [PC] Emergency drill: step-1 account turns on Unlimited Vault Access, reason "KAN-31 drill", then off. Export, send. → Banner on every user's screen; within 15 minutes, incident "PAM vault emergency mode was turned on", High. Close it with KAN-31. **LIVE**

## Say this (in your own words)

- Microsoft has no vault that checks out and rotates an AD admin password; LAPS covers local accounts only. I added a real vault for that one gap and kept Key Vault for programs. (ADR 0036, ADR 0050)
- The vault trusts Entra by SAML: only four role groups get an assertion, and the break-glass group can never be one of them; the plan refuses it. (`modules/pam-vault-sso` tests)
- A Tier-0 logon on the domain controller with no vault check-out around it is an alert: the vault's own audit feeds the rule. The vault resets the Tier-0 passwords with one reconcile account, which is Tier 0 too. I played requester and approver with two accounts: that shows the mechanics, not two people. (`tier0-logon-without-checkout.kql`, ADR 0050)

## If it goes wrong

- Delinea says "Username not found": the NameID does not match. Platform: map `nameidentifier` to sub. Secret Server: NameID must equal the vault user name (UPN).
- Group mapping ignores the role claim (check): give vault roles by hand from the upn; write it in the ticket.
- The engine stays offline: DC01 is below Delinea's 4-core advice, or deallocated (19:00). Start DC01; look at the engine log on DC01.
- Step 10 "access denied": SDProp has not yet copied the AdminSDHolder grant to the two accounts (up to 60 minutes; `02-Configure-Domain.ps1` starts it at once). Check the grant on `tier0-admin-01` > Security; do not add a grant by hand.
- Session launch and session recording: not run. The vault records only the sessions it launches, and it has no network path to DC01 in this run (backlog N05). The Session Recording licence is a second reason.
- Step 12 silent: `tier0-logon-without-checkout` is still in `itdr_exclude_rules`, or SecurityEvent rows are missing (chapter 16).
- Step 14 apply refused by Sentinel: `VaultCheckout_CL` has no rows yet, or `vault_feed_v2_columns` is still false. Do step 13 first.
- Step 15 no incident: `terraform output identity_additions_rules` must list `pam_vault_emergency_access`; the feed must name the two Operations (`feed-config.json` `"confirmed": true`).

## Undo

PR `enable_pam_vault_sso = false` and `enable_pam_vault_emergency_rule = false`. Uninstall the engine from DC01. The trial ends by itself; no card.

## Integration record (for `lab/docs/integrations.md`)

### 12. Delinea Secret Server (PAM vault): SAML

**Requirements (intake).** Business owner: Identity platform owner (scenario role). Data: privileged credentials (restricted); the audit holds no secret value. Sign-in: SAML (field 4). Local accounts: one vault emergency account with MFA, never SSO (ADR 0050). Provisioning: none; users come from the SAML assertion or by hand (check). Roles → groups: four `Vault.*` app roles, one group each; Break-Glass-Admins refused. Review tier: T1 (privileged access). Logging: Entra sign-in log; vault audit → `VaultCheckout_CL`. Rollback: `enable_pam_vault_sso = false`; the local emergency account still signs in.

**Protocol detail.**

| Item | Value | Source |
|---|---|---|
| App | Non-gallery SAML app "Contoso PAM Vault (Delinea Secret Server)", `azuread_application_from_template` | `modules/pam-vault-sso` (arrives with the Terraform pull request on Day 0) |
| Entity ID (Identifier) | Platform: `https://<host>.delinea.app/identity-federation/saml/assertion-consumer` (Delinea says to paste the callback URL here; check). Secret Server Cloud: the Entity ID in Secret Server's own SP metadata | Delinea Platform "Entra ID SAML/OIDC Federation"; Learn tutorial |
| Reply URL (ACS) | Platform: same as the identifier. Secret Server Cloud: `https://<host>/SAML/AssertionConsumerService.aspx` | same |
| Logout URL | Platform: `.../identity-federation/saml/logout-consumer`. Secret Server: `https://<host>/saml/SLOService.aspx` | same |
| Initiation | SP-initiated (vault URL) and IdP-initiated (My Apps tile) | Learn tutorial |
| NameID | Platform: `user.objectid`, persistent. Secret Server: `user.userprincipalname` (must equal the vault user name) | claims-mapping policy |
| Claims | `upn`, `emailaddress` (mail), `name` (displayname), role claim (`Vault.*`) | claims-mapping policy; app roles |
| Signing | Entra-minted certificate, ends 2027-12-31; the same certificate is the custom signing key for the restricted claims | `azuread_service_principal_token_signing_certificate` |
| Assignment | Required; four groups | `app_role_assignment_required = true` |
| Status | BUILT, tested with mocks, not run | ADR 0050 |
