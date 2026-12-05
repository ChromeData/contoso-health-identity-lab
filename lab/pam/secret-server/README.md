# lab/pam/secret-server: the Delinea vault's audit, sent to Sentinel

**Status: BUILT and tested offline, not run.** No vault exists yet ([ADR 0050](../../docs/adr/0050-delinea-secret-server-beside-key-vault-and-bastion.md), [runbook 31](../../../demo/walkdown/31-a-real-pam-vault.md)).

`ss_audit_feed.py` turns a Delinea Secret Server audit export into rows of the custom table `VaultCheckout_CL`. Two rules read them:

- `lab/kql/tier0-logon-without-checkout.kql`: a Tier-0 logon on DC01 with no check-out around it. The rule is unchanged; only its data source is new.
- `lab/kql/pam-vault-emergency-access.kql`: every use of Unlimited Vault Access.

| File | What it is |
|---|---|
| `ss_audit_feed.py` | `build` prints the rows; `send --yes` posts them to the Logs Ingestion API with an Entra token from `az`. No stored secret. |
| `feed-config.json` | Field names, action names, and the secret-name-to-AD-account map. **`"confirmed": false`**: the names are not in Delinea's public docs. Fix them from a real export on trial day 1. |
| `tests/` | 17 offline tests, with a deliberately wrong config (a typo in an Operation) and a time with no zone, which the script must refuse. |

## Run

```bash
python3 lab/pam/secret-server/ss_audit_feed.py build --input audit.json
python3 lab/pam/secret-server/ss_audit_feed.py send --input audit.json \
  --endpoint "$VAULT_INGEST_ENDPOINT" --dcr-id "$VAULT_INGEST_DCR_ID" --yes
python3 -I -m unittest discover -s lab/pam/secret-server/tests -v
```

Sending needs "Monitoring Metrics Publisher" on the DCR. That is a human grant, the same as for `lab/scripts/monitoring/ingest-vault-audit.sh`.

## Limits

- The feed runs when you run it. It is not a live stream. For the demo, run it after each step.
- A secret that is not in `feed-config.json` `secrets` is sent with `AccountResolved = false`. The Tier-0 rule then treats a logon as uncovered (fail-safe).
- An unknown action is counted and not sent.
