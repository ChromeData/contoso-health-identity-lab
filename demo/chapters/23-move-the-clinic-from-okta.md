# 23. Move the clinic from Okta

Migrations · [Contoso Health Identity Lab](../../README.md)

**The hospital bought a clinic with three apps in Okta. One app moved to Entra, with a timed rollback. A tracker from live reads shows why the other two did not move.**

- **Moved:** Clinic Lab Results trusts Entra (E184): cut-over 30 s, rollback 34 s, cut-over back 26 s.
- **Not moved:** Clinic Billing (no billing service provider in the lab), Clinic Scheduling (a bookmark: the vendor has no SSO), the clinic users, their MFA, and the Okta app itself (active, assigned, hidden).
- **Rollback means:** `cutover.mjs` points the app back at Okta and shows the Okta tile again, with a targeted apply of the Okta root.

![Move the clinic from Okta](../loops/23-move-the-clinic-from-okta.webp)

[Full clip, 1:19](../videos/N14-okta.mp4)

## Where it lives

| | |
|---|---|
| **Code** | [The Okta apps (Terraform)](../../lab/terraform/okta/clinic-apps.tf) · [The migration code](../../lab/okta-migration/README.md) · [The tracker](../../lab/okta-migration/tracker.md) |
| **Test** | [Okta Terraform tests](../../lab/terraform/okta/tests) · [Migration tests](../../lab/okta-migration/tests) |
| **Evidence** | [The first run](../../lab/evidence/okta-migration/20261107T010713Z) · [Capture log, rows E58, E184](../../lab/evidence/capture-log.csv) |
| **Decision** | [ADR 0022: Okta and Entra together, as code](../../lab/docs/adr/0022-okta-coexistence-as-code.md) |
| **Runbook** | [Okta to Entra migration](../../lab/docs/okta-migration-runbook.md) |

---

[← 22. Move an app from AD FS](22-move-an-app-from-ad-fs.md) · [All chapters](../../README.md) · [25. Identity for AI agents →](25-identity-for-ai-agents.md)
