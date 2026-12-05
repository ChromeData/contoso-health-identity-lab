# lab/policy: rules on the Terraform plan

conftest judges the JSON plan (`terraform show -json`) before anyone applies it. Decision: [ADR 0083](../docs/adr/0083-rules-on-the-plan-and-supply-chain-basics.md). Runbook: [C04](../../demo/walkdown/backlog/C04-rules-on-the-plan.md).

| Rule | Refuses |
|---|---|
| BG1, BG2 | A Conditional Access policy with no exclusion, or an update that removes one (break-glass, ADR 0003) |
| SP1, SP2, SP3 | A new standing directory role outside the reviewed allowlist; an active PIM-for-Groups assignment with no end; Owner, User Access Administrator, RBAC Administrator or Contributor at subscription or management-group scope |
| PS1, PS2, PS3 | Anonymous blob access, a public container, a Google bucket or dataset open to `allUsers`. One reviewed exception for PS1 and PS2: the certificate revocation list of backlog D02 (RFC 5280: it must be readable without a sign-in) |

## Run

```bash
bash lab/policy/install-tools.sh ~/.local/bin   # OPA v1.23.0, conftest 0.71.1, SHA-256 checked
bash lab/policy/run.sh                          # unit tests + positive control
bash lab/policy/run.sh plan.json                # also judge a real plan
```

`run.sh` passes only when the good fixture passes AND the bad fixture is refused with all eight rule ids.

## Files

- `terraform/*.rego`: the rules; `terraform/policy_test.rego`: 27 unit tests
- `data/standing-access.json`: the reviewed exceptions to SP1, SP3, PS1 and PS2, each with a reason
- `fixtures/plan-good.json`, `fixtures/plan-bad.json`: synthetic plans in the shape of `terraform show -json`
- `findings/2026-12-05-run.txt`: the first run record (24/24, refused as expected)
- `findings/2026-12-05-run-2.txt`: the run after the D02 CRL exception was added (27/27, refused as expected)

## Status

RAN · harness (2026-12-05) on fixtures; no real lab plan judged yet.
