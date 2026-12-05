# 5. The employee changes jobs

Day 7 · 45 min · cost: DC01 running (about $0.17 an hour)

## Ticket (open it first)

- **Summary:** Ch05: move a nurse from Nursing to ICU in HR; access follows
- **Priority:** High
- **Request:** HR moves Marcus Bello (test nurse) from Nursing to ICU. His access must change from the new department, with no ticket to IT.
- **Done when:** Entra shows department ICU and the "ICU - Critical Care Apps" package delivered automatically.

## Must already exist

Chapters 1 to 3. Marcus Bello in Nursing in HR, AD and Entra, with the Nurse package (chapter 1, H5 to H8). DC01 started (`preflight.sh` READY).

## Steps

1. [PC, WSL] `lab/scripts/demo/preflight.sh`. → READY (DC01 up, agent up, no quarantine). **LIVE (no camera)**
2. [PC] ServiceNow HR: Marcus Bello > Jobs > his primary Job > Department ICU > Save. **LIVE**
3. [PC] GitHub > Actions > `hr-feed`. → One mover sent. **LIVE**
4. [PC] Entra > Users > Marcus Bello > Properties. → Department ICU (after the next Cloud Sync cycle). **LIVE**
5. [PC] `lab/scripts/powershell/03-Mover.ps1` (Marcus is its default subject; it checks, and it is the fallback; it does not write the department of a synced user, it waits for HR's value). → The ICU package delivered. **LIVE**
6. [PC] My Access as Marcus, or Entra > Access packages > ICU - Critical Care Apps > Assignments. → Marcus, automatic policy. **LIVE**

## Say this (in your own words)

- In the OrangeHRM test run on 2026-11-07, the job change reached AD 45 s after HR's save and Entra 2 min 15 s after it. The ICU package came 34 min 55 s after the save, from its automatic policy. (E175)
- In the first live run (2026-10-28) the mover waited for DC01 to come back, and the time of the HR send was not recorded. (E52, corrected by E52-corr)
- The department in HR drives the package; nobody assigns it by hand. (ADR 0006)
- Requested access does not follow a move. Nothing removes a requested package (for example ICU - Float Access or Pharmacy) when the job changes: it stays until its expiry (180 days at most), or until IAM runs `03-Mover.ps1` with that package name. A mover who lands in a blocked pair is found only when IAM runs the SoD report, `09-SoD-Report.ps1` (chapter 13); it is not scheduled. The Sentinel rule `sod-violation-granted` is written for this, but it is not deployed: `lab.tfvars` holds it back in `itdr_exclude_rules`, because Sentinel answered 400 "Invalid data model" when it was created (2026-10-29). The cause is not found. (`lab/iga/sod-rules.json`, SOD-01)
- Domain controllers do not shut down at night in production; the lab does it to save money, and pays with sync delays. (field note 4)

## If it goes wrong

- Entra still shows Nursing after 40 minutes: the sync is in quarantine. Run `preflight.sh` again. (field note 4)
- The package does not arrive: the auto-assignment rule does not match "ICU". Check `lab/iga/birthright-rules.json` and the policy in Entra.

## Undo

Move Marcus back to Nursing in HR. The ICU package leaves by the same rule.
