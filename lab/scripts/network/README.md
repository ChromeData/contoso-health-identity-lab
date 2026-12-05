# lab/scripts/network: scripts for the networking backlog (N01-N08)

**Status: BUILT, tested offline, not run.** Nothing here has run against a tenant, a VM or a cloud account.

| File | Chapter | What it does |
|---|---|---|
| [`prove_private_access.py`](prove_private_access.py) | N02 | Resolves a service name from this PC and from DC01, calls it, and fails unless it is private inside and refused outside. |
| [`app-proxy/join-app01.py`](app-proxy/join-app01.py) | N03 | Runs the two scripts below in order. The offline-join blob stays in memory and reaches APP01 as a protected parameter. |
| [`app-proxy/10-Prepare-App01-OnDc.ps1`](app-proxy/10-Prepare-App01-OnDc.ps1) | N03, N07 | On DC01: offline-join blob, Kerberos constrained delegation to APP01's own HTTP SPN, Enroll on the WebServer template. |
| [`app-proxy/20-Install-App01.ps1`](app-proxy/20-Install-App01.ps1) | N03 | On APP01: domain join, IIS with Windows authentication, connector prerequisites (TLS 1.2, HTTP/2 off). |
| [`app-proxy/New-AppProxyApplication.ps1`](app-proxy/New-AppProxyApplication.ps1) | N03 | Microsoft Graph: publishes the site with Entra pre-authentication and Kerberos SSO; prints the appId for CA070. `-WhatIf` prints the bodies only. |
| [`certs/Get-CertificateExpiry.ps1`](certs/Get-CertificateExpiry.ps1) | N07 | Lists each certificate with days left; exit 1 at 30 days or less. |
| [`certs/Request-InternalSiteCertificate.ps1`](certs/Request-InternalSiteCertificate.ps1) | N07 | On APP01: enrols a WebServer certificate from the lab CA and binds it to 443. |
| [`aws/prove_isolation.py`](aws/prove_isolation.py) | N08 | Reads the live AWS VPC and fails on a route off the network, an open security group or a missing Session Manager endpoint. From the owner's lab 12. |
| [`break-tests.sh`](break-tests.sh) | all | Makes 9 deliberate mistakes in scratch copies of the Terraform and checks that a test catches each one. |

## Tests

```
python -m pytest lab/scripts/network -q                                             # 46 tests
pwsh -NoProfile -Command "Invoke-Pester -Path lab/scripts/network/tests"            # 18 tests
TF=terraform bash lab/scripts/network/break-tests.sh                                # 9 breaks
```
