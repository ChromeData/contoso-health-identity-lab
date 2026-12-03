# 4. Request more access

Day 5 · 1 h · cost: $0

## Ticket (open it first)

- **Summary:** Ch04: a nurse requests ICU float access in ServiceNow; her manager approves
- **Priority:** High
- **Request:** A float nurse needs ICU apps for her shifts. She asks in the ServiceNow portal, her manager approves, and Entra gives the ICU - Float Access package. No admin touches it.
- **Done when:** ServiceNow shows the request closed, and Entra shows the package delivered with an end date 180 days out.

## Must already exist

Chapter 3. ServiceNow `dev467702` awake (task B3). Two test users from HR: a nurse and her manager.

## Steps

1. [PC] PR flow (P1 to P11 in [19](19-change-access-with-code.md)), branch `kan-04-servicenow`: `enable_servicenow_sso`, `enable_servicenow_provisioning`, `servicenow_provisioning_job_enabled`, `enable_servicenow_fulfilment` = `true`. Set repo Variable `TF_SERVICENOW_INSTANCE_URL` first. **LIVE**
2. [PC, WSL] [`lab/servicenow/README.md`](../../lab/servicenow/README.md), "Order": `python3 -I lab/servicenow/apply.py`. → The catalog item and the fulfilment app id are set. **LIVE (no camera)**
3. [PC] As the nurse: ServiceNow portal (Entra sign-in) > the ICU float catalog item > a reason > Submit. → A request number. **LIVE**
4. [PC] As the manager: the approval > Approve, with a reason. **LIVE**
5. [PC] Entra > Identity Governance > Entitlement management > Access packages > ICU - Float Access > Assignments. → The nurse: Delivered, end date in 180 days. **LIVE**
6. [PC] ServiceNow: the request. → Closed complete. **LIVE**

## Say this (in your own words)

- The first real request ran in My Access: the nurse asked with a reason, her manager approved with a reason, and Entra delivered the package 5 seconds after the approval. (E92)
- Later the same grant ran end to end from the ServiceNow portal, with a real fulfilment app that holds a certificate and no Graph permission. (E182)
- ICU - Float Access is a request package with a 180-day expiry: the expiry plus the manager's re-approval is its certification. (ADR 0012, E110)

## If it goes wrong

- REST calls to ServiceNow return 401: basic auth on the new instance is not proven yet. Use the UI path and check the user's roles.
- The instance is asleep: sign in at developer.servicenow.com and wake it. Wait 5 minutes.
- "You cannot request access": the nurse holds a package that conflicts. That is chapter 13, not a fault.

## Undo

Entra: the assignment > Remove. ServiceNow: close the request. Flags back to `false` by PR if you stop here.
