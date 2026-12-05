# 22. Move an app from AD FS

Day 11 (optional: first to drop) · 3 h · cost: DC01 running, a public IP for the window (about $0.005 an hour)

## Ticket (open it first)

- **Summary:** Ch22: move the claims viewer app from AD FS to Entra, with its claim rules
- **Priority:** Low
- **Request:** One app signs in through AD FS on DC01. Build its Entra twin as code, convert the claim rules, test it, and say plainly that the cut-over did not run in the first build.
- **Done when:** The Entra app exists, the AD FS tests pass, and the ticket says whether the cut-over ran this time.

## Must already exist

Chapter 2 (DC01, Cloud Sync). Your operator IP in the pipeline config vault (`tf-operator-ip-ranges`).

## Steps

Follow [`lab/adfs/README.md`](../../lab/adfs/README.md), "Run order (STE)". In short:

1. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-22-adfs-window`: `enable_adfs_https = true`. → A public IP on DC01, port 443 from your /32 only. **LIVE**
2. [PC, WSL] The AD FS install and the relying party scripts, through `run-on-dc.py`. → **LIVE (no camera)**
3. [PC] Sign in to the claims viewer through AD FS. → **RECORD if short of time:** [`lab/evidence/adfs-migration/20261107T0131Z/`](../../lab/evidence/adfs-migration/20261107T0131Z/).
4. [PC] PR `kan-22-claims-app`: `enable_claims_viewer_app = true` and the two group ids. → The Entra app ([`lab/terraform/modules/apps/claims_viewer.tf`](../../lab/terraform/modules/apps/claims_viewer.tf)). **LIVE**
5. [PC] PR `kan-22-close`: `enable_adfs_https = false`. → The public IP goes. **LIVE**

## Say this (in your own words)

- For one app the lab built AD FS on DC01, the relying party with real claim rules, the Entra app as code with the rules converted, a claims diff, and a one-command cutover and roll-back. (ADR 0009)
- The tenant's domain is never federated: those phases stay design only. Say plainly what did not run. (ADR 0009)
- Connect Health can be registered with no person at the server and no Conditional Access change. That is built, not run. (ADR 0031)

## If it goes wrong

- Behind on Day 12: drop this chapter first (RUN-PLAN, drop rule). Show the earlier record.
- The AD FS page does not load: the public IP or NSG rule is missing, or your IP changed. Update `tf-operator-ip-ranges`.

## Undo

Step 5. Then the Day 11 PR `enable_dc = false` removes DC01.
