# N04. Identity-based network access: Microsoft Entra Private Access

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

**Needs a licence no planned trial covers. Low value for its cost: run it last, or keep it as a talk track only.** Only inside an Entra Suite trial, on the hub day after N03 · 1.5 h · cost: APP01 while it runs (about $0.05 an hour); the test device is the chapter 32 VirtualBox VM on this PC ($0); the licence: Entra Suite $12 per user per month paid yearly if bought (Microsoft Entra pricing page, 2026-12-05). Trial: Learn has a "Try Microsoft Entra Suite for free" guide; length and user count not stated: check on the day. **Sign-up:** the Entra Suite trial, started by you (it starts a clock).

## Ticket (open it first)

- **Summary:** N04: Private Access app segment for APP01:443 behind CA071; compare with the VPN
- **Priority:** Low
- **Request:** Reach the same internal site through Global Secure Access instead of a published URL or a VPN: one app segment, a compliant device and MFA in front, nothing else on the network reachable. Test from a device that is NOT inside the lab network.
- **Done when:** the chapter 32 device (compliant, client on, on the internet, not in the lab VNet) opens `https://app01.<domain>`; with the client off it cannot; the sign-in log shows CA071 report-only "would block" for a non-compliant attempt; the comparison table is filled.

## Must already exist

N03 (APP01 with an active connector, version 1.5.3417.0 or later). The chapter 32 device: the Windows 11 VirtualBox VM on this PC, Entra joined, Intune enrolled and compliant (CA005). It reaches the internet through the PC, and has no route into `vnet-identity-lab`, so only Private Access can take it to APP01. Do **not** use the Intune PC (`vm-win11-01`): it is inside the lab VNet and reaches APP01 and DC01 directly, with or without Private Access, so its test proves nothing. An **Entra Suite trial** started by you in Microsoft 365 admin center > Billing > Purchase services (start it on this day only). Roles: Global Secure Access Administrator and Application Administrator.

## Steps

1. [PC] Entra admin center > Global Secure Access > Applications > Enterprise applications > New application. Name "Clinical Handbook (Private Access)", connector group Default. → Saved. **LIVE**
2. [PC] Add application segment: Destination type Fully qualified domain name, `app01.<domain>`, port 443. Apply, Save. **LIVE**
3. [PC] The app > Users and groups > add `App-ClinicalHandbook` (a direct group, nested groups are not supported). **LIVE**
4. [PC, WSL] PR: `net_ca071_app_id = "<the app's appId>"`, `net_ca071_group_object_ids = ["<group id>"]` (with `enable_net_access_policies = true`). → CA071 planned, report-only. **LIVE**
5. [PC] Global Secure Access > Connect > Traffic forwarding > Private access profile: On. Wait 15 minutes (Learn). **LIVE**
6. [Chapter 32 device] Before the client: browse to `https://app01.<domain>`. → The name does not resolve, or the connection times out: the device is outside the lab network. **LIVE**
7. [Chapter 32 device] Install the Global Secure Access client (Global Secure Access > Connect > Client download), sign in as the test user. Browse to `https://app01.<domain>`. → The page with `CORP\<user>`. **LIVE**
8. [Chapter 32 device] `Test-NetConnection 10.42.2.4 -Port 445`. → False: only the segment is tunnelled, not the network. **LIVE**
9. [PC] Make the device non-compliant the way chapter 32 does (its non-compliant test), sign in again, browse to the site. Sign-in logs > the sign-in > Report-only. → CA071: "Report-only: Failure" (would block). It still works, because CA071 is report-only. **LIVE**
10. [PC] Global Secure Access > Monitor > Traffic logs. → Rows for the user and the segment. **LIVE**
11. [PC] Fill the VPN comparison table (ADR 0063) with what you saw here and in N05. **LIVE**

## Say this (in your own words)

- Private Access uses the same outbound-only connector as application proxy, but reaches any TCP or UDP port, and Conditional Access decides per app segment. (Learn, "What is Global Secure Access?")
- The test device is on the internet, not in the lab network: without the client it cannot reach APP01 at all, with the client it reaches one address and port. (ADR 0063 amendment)
- Private Access is in the Entra Suite or standalone, not in E5; the users also need Entra ID P1 or P2. (Learn, licensing overview, read 2026-12-05)

## If it goes wrong

- No "Enterprise applications" under Global Secure Access: the licence is not active yet. Read Billing > Your products.
- Step 6 already opens the site: the device can reach the lab network (a VPN profile from N05 is connected, or a hosts entry). Disconnect it; the test is only valid from outside.
- The client shows the profile but the site times out: the segment uses the FQDN, so the connector resolves it with DC01. Check APP01 uses DC01 for DNS.
- The site asks for a password: the device is Entra joined, not domain joined, so it has no Kerberos ticket for APP01. Add DC01 (ports 53, 88, 389) as a second segment for Kerberos SSO (Learn, "Kerberos SSO" for Private Access), or accept the prompt for this demo. Check on the day.

## Undo and stop billing

Private access profile: Off. Uninstall the client from the device. Delete the app. PR: clear `net_ca071_app_id`. Microsoft 365 admin center > Billing > Your products > Entra Suite trial > Recurring billing: Off.
