# 22. Move an app from AD FS

Migrations · [Contoso Health Identity Lab](../../README.md)

**One app moves from AD FS, an older sign-in server, to Entra. The build and the tests are complete. The cut-over did not run.**

- **Moved:** nothing. **Built and tested:** AD FS on the domain controller with 5 real sign-ins (E140), the Entra app as code, the converted claim rules, and the claims diff.
- **Not run:** the cut-over (`cutover.sh entra`). The domain was never federated. AD FS ran on DC01, not on a farm.
- **Rollback means:** `cutover.sh adfs` points the app back at AD FS. The relying party stays until the quiet-period gate passes.

![Move an app from AD FS](../loops/22-move-an-app-from-ad-fs.webp)

[Full clip, 1:02](../videos/N13-adfs-to-entra.mp4)

## Where it lives

| | |
|---|---|
| **Code** | [The AD FS exercise](../../lab/adfs/README.md) · [The Entra app (Terraform)](../../lab/terraform/modules/apps/claims_viewer.tf) |
| **Test** | [AD FS tests](../../lab/adfs/tests) |
| **Evidence** | [The AD FS sign-ins (the cut-over did not run)](../../lab/evidence/adfs-migration/20261107T0131Z) |
| **Decision** | [ADR 0009: how AD FS is retired](../../lab/docs/adr/0009-adfs-to-entra-id-retirement-path.md) |

---

[← 35. Tenant settings as tests](35-tenant-settings-as-tests.md) · [All chapters](../../README.md) · [23. Move the clinic from Okta →](23-move-the-clinic-from-okta.md)
