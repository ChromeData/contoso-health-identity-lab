# 17. Detection in Splunk

Day 8 · 1 h · cost: $0 (Splunk in a container in WSL on this PC)

## Ticket (open it first)

- **Summary:** Ch17: the same detection rules in Splunk, tested on the same test events, then on live rows
- **Priority:** Low
- **Request:** Run the SPL twins of the KQL rules in Splunk: first on the synthetic cases, then on the live rows copied from Log Analytics.
- **Done when:** Splunk shows the PIM activation search returning the same activation as Sentinel in chapter 16.

## Must already exist

Splunk in WSL Ubuntu (Docker; the clone at `/opt/contoso-health-identity-lab`; Splunk terms accepted on this PC on 2026-11-15). Chapter 16 step 4 done.

## Steps

1. [PC] WSL: `cd /opt/contoso-health-identity-lab/lab/splunk && ./splunk-up.sh` ([`lab/splunk/README.md`](../../lab/splunk/README.md), "Run order"). → Splunk Web at `http://127.0.0.1:8000`; index, app, alerts and HEC verified. **LIVE**
2. [PC] WSL: `lab/splunk/replay-synthetic.py --dry-run`, then `lab/splunk/replay-synthetic.py`. → It sends the harness cases to `index=entra`, runs every Contoso search, and writes `lab/evidence/splunk/<UTC>/results.json`. **LIVE (offline, can be done before the clock)**
3. [PC] Splunk > Search & Reporting > Alerts (filter `Contoso`) > Activity > Triggered Alerts. → The PIM activation alert fired on its cases. **LIVE**
4. [PC] Live rows, on demand: `./ingest-from-loganalytics.sh --timespan PT24H`. It needs `az` signed in inside WSL ([BUILD-ON-THIS-PC](BUILD-ON-THIS-PC.md)); the old 5-minute feed was a Mac LaunchAgent and is not used. → Rows from the new workspace. **LIVE**
5. [PC] VS Code: `lab/splunk/detections/pim-activation.spl` next to `lab/kql/pim-activation.kql`. **LIVE**

## Say this (in your own words)

- The first Splunk run replayed 215 synthetic events; 14 of 22 searches fired, 3 stayed quiet on cases that should fire. (E59)
- After the fixes, 277 cases: 22 of 22 searches returned rows, the same as the KQL side. The 7 rules written later have SPL twins that never ran in Splunk. (E61, `lab/kql/README.md`)
- In the first run, a feed on the Mac copied the new Log Analytics rows to Splunk every 300 seconds. On those live rows, one search fired: the failed sign-in spike, as its Sentinel twin did. (E113)

## If it goes wrong

- Splunk finds 0 live events: the workspace has no new rows (the same thing happened after the trial ended), or the time range is wrong. Check Log Analytics first.
- Never run the on-demand ingest while the live feed is installed: the same rows arrive twice (`lab/splunk/README.md`).

## Undo

WSL: `docker compose stop`. Nothing in Azure.
