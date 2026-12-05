# ADR 0051: Device health as a gate for admins, with a $0 compliant device

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

- **Status:** Accepted (lab), 2026-12-05. BUILT and tested with mocks, not run: CA031 (`modules/admin-device-gate`, 8 mocked runs), the compliance policy (`lab/terraform/intune`, 7 mocked runs), the alarm (`lab/kql/admin-signin-noncompliant-device.kql`, 4 harness cases checked offline, not run on an engine). Builds on CA005 and `modules/intune-vm`, which ran in the first tenant (ADR 0036 evidence: `CH-WIN11-01` compliant, 2026-10-29).
- **Date:** 2026-12-05
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.

## Context

Admin portals should open only from a managed, healthy device. The first run proved it on a pilot: CA005 (compliant device for the admin portals, pilot group only, enforced) and `CH-WIN11-01`, an Azure VM. The walk-down's money guard leaves that VM out (RUN-PLAN, "Leave out: the Intune VM"). The chapter needs a compliant device at $0, and the production-shaped policy on the admin roles.

## Options considered: the device

Prices: Azure Retail Prices API, eastus2, read 2026-12-05.

| Option | Cost in the 30 days | Effort | Licence | Verdict |
|---|---|---|---|---|
| A. `modules/intune-vm` in Azure, a few hours on Day 10 | B2s $0.0416/h (Windows_Client, base rate) x 3 h = $0.12; OS disk about $0.20 a day; it needs DC01's NAT gateway (Days 2 to 11 only) and a Bastion hour to sign in (Premium $0.45/h, shared with chapter 10 if it fits). **About $0.35 to $0.80** | Low: the code ran in the first run | Windows 11 Enterprise on Azure needs multitenant hosting rights; Microsoft lists M365 E3/E5. Whether a **trial** E5 gives them is not confirmed (module header) | Fallback |
| B. **Windows 11 Enterprise evaluation in VirtualBox on the owner's PC** | **$0** | About 1.5 h: download the ISO, make the VM (EFI, Secure Boot, TPM 2.0), join it to Entra at setup | Evaluation: 90 days, no product key, registration form; Microsoft aims it at IT professionals who evaluate Windows for their organization (Evaluation Center, 2026-12-05). VirtualBox base package: GPLv3; Extension Pack: free for personal use (PUEL; VirtualBox Licensing FAQ, updated 2024-09-12). Not needed for this chapter | **Chosen** |
| C. The owner's phone (Android work profile or iOS) | $0 | Low | Intune Plan 1 in the E5 trial | Rejected: admin portals from a phone is not how admins work, and it puts a lab profile on a personal phone |
| D. The owner's Windows 11 Home PC itself | $0 | Low | Intune now lists Windows 11 Home as supported (Learn, supported OS, updated 2026-07-01) | Rejected: it would put a throwaway tenant's policies on the owner's daily PC, and Home cannot join Entra |

**Why B.** It costs nothing, it is a real Windows 11 Enterprise joined to Entra and enrolled in Intune, and the owner can break it on purpose (firewall off) to show a refusal. The PC has 31 GB of memory, so a 6 GB VM fits beside WSL.

**What B cannot prove.** Microsoft says Hyper-V and Azure VMs cannot do enrollment attestation (Learn, Windows enrollment attestation). Health attestation for compliance on a VirtualBox VM is not confirmed. So the policy on B uses checks a VM can pass and fail for real: OS build, firewall, Defender and real-time protection. BitLocker is refused for B at plan time. Option A keeps the health-attestation checks.

**Licence gaps, said plainly.** The evaluation's own licence terms are shown at install; they were not read for this record. Read them at install, and stop if they forbid this use. Windows 11 Home cannot run Hyper-V, so VirtualBox runs on the Windows hypervisor that WSL 2 turns on; it is slower (not measured here).

## Decision

1. **Device:** option B, `CH-WIN11-02`, Entra joined at setup, enrolled through MDM user scope (the pilot group).
2. **Compliance policy as code:** `lab/terraform/intune` (a person applies it; CI holds no Intune write, ADR 0036). Graph beta, because the firewall and Defender settings are not in v1.0.
3. **CA005 stays the enforced pilot** (admin portals, pilot group). Its enforcement is the "compliant gets in, non-compliant is refused" proof.
4. **CA031 is the production shape, report-only:** all 14 admin roles, all resources, compliant device required, Break-Glass-Admins excluded. Enforcement is refused at plan unless `allow_enforcement = true` and an exception group exists. Reason: the owner's PC is not enrolled; enforced, CA031 locks the owner out.
5. **Alarm:** `admin-signin-noncompliant-device.kql`. In report-only it lists every admin sign-in CA031 would block: that list is the readiness report. Enforced, a refusal is Medium.

## Consequences

- The evaluation expires 90 days after install; the run is 30 days. Install it on the day of the chapter, not before.
- The VM must be deleted, and its device deleted from Intune and Entra, at the tear-down (a re-join with the same name fails).
- An Entra-joined VM on the owner's PC signs in to the lab tenant only. It does not touch the owner's own accounts.

## How it is measured

| Measure | Source | Target |
|---|---|---|
| The VM reports compliant | Intune > Devices > Windows | Compliant |
| Pilot user, compliant VM, admin portal | Sign-in log, CA005 | Success |
| Pilot user, owner's PC | Sign-in log, CA005; error 53000 | Failure: device not managed |
| Pilot user, VM with firewall off, after sync | Intune: Not compliant; sign-in log CA005 | Failure: device not compliant |
| CA031 in report-only | Sign-in log, `admin-signin-noncompliant-device.kql` | Every admin sign-in from the PC is "would-block" |

Filled in only after a real run.

## Amendment (2026-12-05, second review)

The open risk is not the 90 days: it is whether Windows 11 with TPM 2.0 and Secure Boot installs and boots in VirtualBox on the Windows hypervisor of this Home PC. Found on Day 12 only, its fallback (the Azure VM) breaks the $30 guard. So RUN-PLAN B18 now installs Windows to the first setup screen before the clock, at most 50 days before Day 0, reads the licence terms, and takes a snapshot. The join to the new tenant still happens on Day 12. This replaces "install it on the day of the chapter, not before".

## Revisit trigger

A compliant physical admin workstation exists; or the trial ends.

## Sources (checked 2026-12-05)

1. Windows 11 Enterprise evaluation (90 days, ISO, registration): https://www.microsoft.com/en-us/evalcenter/evaluate-windows-11-enterprise
2. Intune supported operating systems (updated 2026-07-01): https://learn.microsoft.com/en-us/intune/fundamentals/ref-supported-platforms
3. Windows enrollment attestation (Hyper-V and Azure VMs cannot attest): https://learn.microsoft.com/intune/device-enrollment/windows/attestation
4. windows10CompliancePolicy (v1.0 property list): https://learn.microsoft.com/en-us/graph/api/resources/intune-deviceconfig-windows10compliancepolicy?view=graph-rest-1.0
5. VirtualBox Licensing FAQ (GPLv3 base, PUEL Extension Pack): https://www.virtualbox.org/wiki/Licensing_FAQ
6. Azure Retail Prices API (B2s, Bastion), eastus2: https://prices.azure.com/api/retail/prices
