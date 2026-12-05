# ADR 0067: The network is one more access control: scope, order and cost rule of the networking backlog

- **Status:** Accepted (design of the backlog). Each chapter has its own record (0060-0066, 0068) and its own status. Nothing in the networking backlog has run.
- **Date:** 2026-12-05 (amended 2026-12-05 after review 2: see the amendment below)
- **Scope:** Contoso Health lab scenario (fictional 5,000-user hospital). Not a real employer.

## Context

The lab is strong on identity (JML, Conditional Access, PIM, PAM, detection) and has almost no networking.
The hospital's security architects ask network questions about every identity control: "What stops a stolen session from reaching the domain controller?", "Why not a VPN?", "Is the vault really private?".
Network resources bill for every hour they exist, and the lab's money guard is $30 for the whole walk-down (RUN-PLAN); the AWS account has no free credit.

## Decision

1. **One theme for every chapter: identity decides who crosses the network; the network limits where a session can go after that.** Each chapter pairs one network control with the identity control that sits in front of it: the firewall with Tier 0 (N01), private endpoints with Entra-only data access (N02), application proxy with CA070 (N03), Private Access with CA071 (N04), the VPN with CA072 (N05), Bastion with PIM (N06), certificates with the trust they carry (N07), AWS isolation with Session Manager and PIM (N08).
2. **Everything is off by default.** No flag is in `lab.tfvars`. Each chapter turns its flag on in one pull request and off again the same day.
3. **Order to keep the fewest things billing at once** (NETWORK-OVERVIEW.md): one DC day for N06 and N02; one "hub day" for N01, N03, N05 and N07, with the firewall and the VPN gateway created at the start and deleted at the end; N04 only inside an Entra Suite trial; N08 on the AWS day with Session Manager. (Changed by the amendment below.)
4. **Money rule:** before the owner stops for the day, `terraform output net_billing_while_idle` is empty, `capture.sh status` shows no Bastion, and the AWS root has `enable_session_manager = false`.
5. **No second VPN and no third-party appliance.** Microsoft-native and AWS-native controls only: the hospital runs Microsoft 365 and Azure, and its AWS account is reached through Entra.

## Consequences

- The networking backlog adds about $5 to $8 in Azure if run in the order given (NETWORK-OVERVIEW.md, "Cost"), plus a licence for N04 if no trial is available.
- Shared files were not edited: the root wiring is `envs/dev/additions-net.tf`; the AWS wiring is `aws/additions-net.tf`; the DC admin path is a one-line change the owner makes.
- ADR 0011's Global Secure Access row is amended by ADR 0063. The ADR index (`lab/docs/adr/README.md`) has rows for 0060-0068.

## Amendment 2026-12-05: the day plan, and the wording of this record (review 2)

- **The hub day.** N06 needs no APP01 any more (it uses the Intune PC), so
  it stays on a DC day with N02. N07 needs APP01, so it moved to the hub
  day. The hub day builds the hub, the firewall, APP01, the flow logs and
  the VPN gateway in **one** pull request, because one apply holds the
  state lock while the gateway builds for 45 minutes or more; CA070 and
  CA072 follow in one access-policy PR; one end-of-day PR turns all of it
  off. NETWORK-OVERVIEW.md has the order and the sums (about $6.10 in Azure
  for the networking part).
- **Wording.** The first version argued from reasons outside the hospital
  scenario. This record is the hospital's engineering record: the
  context and decision 5 now argue from the hospital's questions and
  platforms. The decisions did not change.

## Revisit trigger

The owner drops a chapter, or a price in the overview changes by more than 50 %.
