# 32. Device health as a gate

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Day 12 · 3 h (1.5 h of it is the VM install) · cost: $0 (VirtualBox and the Windows 11 Enterprise evaluation on this PC; Intune and CA in the E5 trial)

Status: built and tested with mocks, not run in a tenant ([ADR 0051](../../lab/docs/adr/0051-device-health-as-a-gate.md)).

## Ticket (open it first)

- **Summary:** Ch32: admin portals only from a managed, compliant device, with a $0 device
- **Priority:** High
- **Request:** Build a compliant Windows 11 device at no cost, put the compliance policy in code, and show both sides: a compliant device gets in, an unmanaged and a non-compliant device are refused, each with the sign-in log line that says why. Put CA031 on the admin roles in report-only and read who it would block.
- **Done when:** Three sign-in log entries (success, not managed, not compliant) are in the ticket, and the CA031 would-block list is attached.

## Must already exist

Chapter 7 (CA005 enforced on Day 9; CA005-Pilot-CompliantDevice has one test user with an E5 licence). VirtualBox 7 installed on the PC. The VM from RUN-PLAN B18: Windows installed to the first setup screen, a snapshot taken, the licence terms read. [ADR 0051](../../lab/docs/adr/0051-device-health-as-a-gate.md) read.

## Steps

1. [PC] Intune admin center > Devices > Enrollment > Windows > Automatic Enrollment: MDM user scope **Some** → `CA005-Pilot-CompliantDevice`. Devices > Compliance > Compliance settings: "Mark devices with no compliance policy assigned as" **Not compliant**. **LIVE**
2. [PC] VirtualBox: VM `CH-WIN11-02` (2 vCPU, 6 GB, 64 GB disk, EFI with Secure Boot, TPM 2.0), made and installed to the first setup screen in RUN-PLAN B18. Restore its snapshot and start it. If B18 was not done: make it now, install from the ISO, and read the licence terms on screen; stop if they forbid this use. **LIVE (no camera for the install)**
3. [VM] Setup: "Set up for work or school". Sign in as the pilot user. → Settings > Accounts > Access work or school: "Connected to Contoso Health's Azure AD". **LIVE**
4. [PC] Intune > Devices > Windows. → `CH-WIN11-02`, Ownership Corporate, Managed by Intune. **LIVE**
5. [PC, WSL] `lab/terraform/intune`: `az login` as your admin (Intune Administrator active in PIM), then `terraform plan -out intune.tfplan` and `terraform apply intune.tfplan`. → 2 added: the policy and its assignment. **LIVE**
6. [VM] Access work or school > Info > **Sync**. [PC] Intune > the device > Device compliance. → Each setting "Compliant": firewall, Defender, real-time protection, OS version. **LIVE**
7. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-32-device-gate`: `enable_admin_device_gate = true`. → Plan: CA031 report-only, 14 roles, break-glass excluded. **LIVE**
8. [VM] Edge as the pilot user: `portal.azure.com`. → Portal opens. Sign-in log > Conditional Access: CA005 **Success**; Device info: compliant, managed. **LIVE**
9. [PC] Private window, same user, same portal. → Refused, error 53000. Sign-in log: CA005 **Failure**; Device info: not managed. **LIVE**
10. [VM] Turn off Windows Defender Firewall (private profile). Sync. → Intune: Not compliant, setting "Firewall". Portal: refused; sign-in log: device managed, not compliant. Turn the firewall back on and sync. **LIVE**
11. [PC] Sentinel > Logs: the query in [`admin-signin-noncompliant-device.kql`](../../lab/kql/admin-signin-noncompliant-device.kql). → Your own admin sign-ins from the PC: Outcome "would-block". Step 9 as the pilot user is CA005, not CA031: it is not on this list. **LIVE**

## Say this (in your own words)

- I built the compliant device for $0: a Windows 11 Enterprise evaluation in VirtualBox, joined to Entra at setup. The Azure VM option cost money and a trial licence may not cover its hosting rights. (ADR 0051)
- Compliance on a VM checks what a VM can really pass or fail: OS build, firewall, Defender. Hyper-V and Azure VMs cannot do enrollment attestation, so I do not pretend. (ADR 0051, Learn)
- CA031 on all admin roles stays report-only, and the plan refuses to enforce it until an exception group exists: enforced today, it would lock me out from my own PC. (`modules/admin-device-gate` tests)

## If it goes wrong

- The VM never shows in Intune: the MDM user scope was set after the join. Set it, then Access work or school > Disconnect, and join again.
- Compliance stays "Not evaluated": Sync on the VM, wait 15 minutes. "No compliance policy" means step 5 did not assign the pilot group.
- Graph 400 on apply: a beta property name changed. Read the error, fix `main.tf`, plan again.
- The PC refuses you too in step 8: you used your admin account, not the pilot user. CA031 is report-only, CA005 covers the pilot only.

## Undo

PR `enable_admin_device_gate = false`. `terraform destroy` in `lab/terraform/intune`. VirtualBox: delete the VM. Delete `CH-WIN11-02` from Intune and from Entra > Devices.
