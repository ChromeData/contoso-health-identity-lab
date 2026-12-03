# 5. The employee changes jobs

Day 7 · 45 min · cost: DC01 running (about $0.17 an hour)

## Ticket (open it first)

- **Summary:** Ch05: move a nurse from Nursing to ICU in HR; access follows
- **Priority:** High
- **Request:** HR moves Marcus Bello (test nurse) from Nursing to ICU. His access must change from the new department, with no ticket to IT.
- **Done when:** Entra shows department ICU and the "ICU - Critical Care Apps" package delivered automatically.

## Must already exist

Chapters 1 to 3. DC01 started (`preflight.sh` READY).

## Steps

1. [Mac] `lab/scripts/demo/preflight.sh`. → READY (DC01 up, agent up, no quarantine). **LIVE (no camera)**
2. [PC] HR system: Marcus Bello > Job > Department ICU > Save. **LIVE**
3. [PC] GitHub > Actions > `hr-feed`. → One mover sent. **LIVE**
4. [PC] Entra > Users > Marcus Bello > Properties. → Department ICU (after the next Cloud Sync cycle). **LIVE**
5. [Mac or PC] `lab/scripts/powershell/03-Mover.ps1` (it checks, and it is the fallback). → The ICU package delivered. **LIVE**
6. [PC] My Access as Marcus, or Entra > Access packages > ICU - Critical Care Apps > Assignments. → Marcus, automatic policy. **LIVE**

## Say this (in your own words)

- In the first live run, the mover reached AD first and Entra at the next Cloud Sync cycle, because DC01 had been shut down and came back. (E52)
- The department in HR drives the package; nobody assigns it by hand. (ADR 0006)
- Domain controllers do not shut down at night in production; the lab does it to save money, and pays with sync delays. (field note 4)

## If it goes wrong

- Entra still shows Nursing after 40 minutes: the sync is in quarantine. Run `preflight.sh` again. (field note 4)
- The package does not arrive: the auto-assignment rule does not match "ICU". Check `lab/iga/birthright-rules.json` and the policy in Entra.

## Undo

Move Marcus back to Nursing in HR. The ICU package leaves by the same rule.
