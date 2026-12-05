# GitHub Actions into AWS with OpenID Connect (chapter 30, ADR 0045)

Status: built and tested with stubs (`tests/aws-oidc-proof.test.sh`), not run against AWS.

The workflow `.github/workflows/aws-oidc-proof.yml` runs `aws-oidc-proof.sh`. It asks GitHub for an OIDC token, assumes the read-only role from `lab/terraform/aws/github-oidc.tf` (trust: this repository's `main` branch, audience `sts.amazonaws.com`), reads Identity Center, is denied a write, and shows AWS refusing a token minted for another audience. From any other branch it shows AWS refusing the role. No AWS access key exists anywhere.

## Test offline

```
bash lab/oidc/aws/tests/aws-oidc-proof.test.sh
```
