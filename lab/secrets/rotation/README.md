# lab/secrets/rotation: a client secret that rotates itself

On this branch, the Terraform this page names (new modules, roots and flags) arrives with the Terraform pull request on Day 0.

Key Vault publishes SecretNearExpiry 30 days before expiry; Event Grid calls this function; it adds a new password to `app-clinic-portal` in Entra, writes it as a new Key Vault version, and retires old passwords 24 hours after their replacement. A failed write removes the new password, so the old one keeps working. Decision: [ADR 0087](../../docs/adr/0087-event-driven-secret-rotation.md). Runbook: [C08](../../../demo/walkdown/backlog/C08-secrets-that-rotate-themselves.md). Infrastructure: `modules/secret-rotation` (arrives with the Terraform pull request on Day 0).

| File | What |
|---|---|
| `rotator.py` | The logic, with the clients passed in |
| `function_app.py` | Azure Functions triggers (Event Grid, HTTP) and the Graph and Key Vault clients |
| `consumer.py` | The app that uses the secret: reads it by name, signs in, prints the version, never the value |
| `tests/test_rotator.py` | 8 cases with fakes: `python3 -I -m unittest discover -s lab/secrets/rotation/tests -v` |

Origin: the idea (rotate with the old credential still valid, and prove a failure leaves it working) comes from the archived GCP rotation lab (PAM-Cloud-Labs, `archive/lab-16-gcp-secrets-rotation`); this version runs on the real Azure and Entra services.

**Status:** BUILT. Not deployed.
