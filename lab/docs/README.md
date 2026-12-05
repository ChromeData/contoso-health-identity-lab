# Documents: decisions, operations and risk

This page is the index of `lab/docs/`. The folder index for all of `lab/` is [one level up](../README.md).

## Start here

| Document | What it holds |
|---|---|
| [`platform-details.md`](platform-details.md) | Each result of the first run (2026-10-26 to 2026-11-26), its evidence, and the known limits. A dated record. |
| [`assurance.md`](assurance.md) | How each change is reviewed and checked today, and what that does not prove. |
| [`architecture.md`](architecture.md) | The architecture diagram and how to read it. The diagram is dated 2026-10-20 and still shows the earlier PAM harness. |
| [`STAND-INS.md`](STAND-INS.md) | Each system that stands in for a production system, and the line to say about it. |
| [`glossary.md`](glossary.md) | The terms, in plain words. |

## Requirements, design and integrations

| Document | What it holds |
|---|---|
| [`brd.md`](brd.md) | The Business Requirements Document: stakeholders, how the requirements were gathered, BR-01 to BR-24 with their sources and evidence. |
| [`hld.md`](hld.md) | The High-Level Design: context, components, identity flows, trust boundaries and decisions, traced to the BRD. |
| [`integrations.md`](integrations.md) | Each system connected to Entra ID: SAML 2.0, OpenID Connect, SCIM and the other links, with one integration record per app. |
| [`delivery.md`](delivery.md) | How a requirement becomes a Jira ticket, a pull request, an apply and evidence. |
| [`uat/`](uat/README.md) | The application-owner test scripts for the migrated apps. |
| [`project-coordination.md`](project-coordination.md) | The cut-over plan per app, RAID, communication and the weekly status template. |

## Decisions

| Document | What it holds |
|---|---|
| [`adr/`](adr/README.md) | The architecture decision records: the choice, the options and the result. |
| [`standards/`](standards/) | The standards that the code follows, such as the Conditional Access design principles. |
| [`change-record-outside-the-gate.md`](change-record-outside-the-gate.md) | Each change that did not go through the pipeline gate, and why, and the one planned AWS root step of the rebuild. |

## Operations

| Document | What it holds |
|---|---|
| [`runbooks/`](runbooks/) | The procedures: break-glass drill, compromised identity, downtime and more. |
| [`okta-migration-runbook.md`](okta-migration-runbook.md) | The phases of the move from Okta to Entra. |
| [`passwordless-rollout-plan.md`](passwordless-rollout-plan.md) | The plan for the passkey rollout, by persona. |
| [`evidence-capture-plan.md`](evidence-capture-plan.md) | Historical: the capture plan for the first trial window. What ran is in the capture log. |

## Risk and compliance

| Document | What it holds |
|---|---|
| [`threat-model.md`](threat-model.md) | Named identity incidents, each mapped to a control of the lab. |
| [`risk-register.md`](risk-register.md) | The identity risks of the scenario. The CISO accepts the risk. |
| [`compliance-crosswalk.md`](compliance-crosswalk.md) | Each control of the lab in one row, mapped to the frameworks that were checked. |
| [`ciso-brief.md`](ciso-brief.md) | A brief for the CISO: the request, the risk and the licensing. |

## Plans and notes

| Document | What it holds |
|---|---|
| [`roadmap.md`](roadmap.md) | Historical (2026-10-20): the rollout of the platform to 5,000 users, in phases. |
| [`target-state.md`](target-state.md) | The target design of the identity platform (dated 2026-10-20; the principles still hold). |
| [`vendor-evaluation.md`](vendor-evaluation.md) | The comparison of PAM and IGA products. ADR 0036 replaced the PAM part. |
| [`field-notes.md`](field-notes.md) | Real failures from the build: what broke, how it was found, and the change. |
| [`your-turn/`](your-turn/README.md) | Run sheets to do the lab with your own hands. |
