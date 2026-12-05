#!/usr/bin/env python3
"""spend_by_day.py - the walk-down's spend by day, Azure and AWS, beside the plan.

WHY (chapter 33, ADR 0052): a budget mail says a line was crossed, a day
late. This report shows every day's cost, the running total, the plan line
from plan.json, and which budget alerts SHOULD have fired by now, so the
owner can check the mails against the numbers.

SOURCES (all read-only):
  Azure  Cost Management Query API, ActualCost, daily, for the subscription.
         Token from `az account get-access-token`. Free ("Cost Management is
         available to Azure customers ... at no additional cost", pricing
         page, 2026-12-05). api-version 2023-11-01 (verify on first run).
  AWS    Cost Explorer GetCostAndUsage through the `aws` CLI, daily
         UnblendedCost. NOT free: $0.01 per request (Cost Explorer pricing
         page, 2026-12-05). Off unless --aws is given; each run is one
         request.
  Offline: --azure-file / --aws-file read saved responses (the tests use
  these; nothing is called).

THE LIMITS, printed under every report: cost data arrives 8 to 24 hours
late (Learn, "Create and manage budgets"), so today's row is not final;
the budget is an alarm, not a stop.

Usage:
  spend_by_day.py --subscription <guid> --start YYYY-MM-DD [--end YYYY-MM-DD]
                  [--aws --aws-profile idlab-admin] [--plan plan.json]
  spend_by_day.py --azure-file a.json [--aws-file b.json] --start ... --end ...
Exit: 0 ok - 1 the money rule or the guard is broken - 2 bad input.
"""
import argparse
import datetime as dt
import json
import os
import subprocess
import sys
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
API_VERSION = "2023-11-01"


class CostError(Exception):
    pass


# ---------------------------------------------------------------- parsing --
def parse_azure(payload):
    """Cost Management query result -> {date: usd}. Columns are found by
    name, never by position (the API returns them in the order of the
    request, which a later edit could change)."""
    props = payload.get("properties", payload)
    cols = [c.get("name") for c in props.get("columns", [])]
    if "UsageDate" not in cols or not ({"Cost", "CostUSD", "PreTaxCost"} & set(cols)):
        raise CostError(f"Azure result has no UsageDate/Cost columns: {cols}")
    ci = next(cols.index(n) for n in ("CostUSD", "Cost", "PreTaxCost") if n in cols)
    di = cols.index("UsageDate")
    out = {}
    for row in props.get("rows", []):
        d = dt.datetime.strptime(str(int(row[di])), "%Y%m%d").date()
        out[d] = out.get(d, 0.0) + float(row[ci])
    return out


def parse_aws(payload):
    """GetCostAndUsage result -> {date: usd}."""
    out = {}
    for r in payload.get("ResultsByTime", []):
        d = dt.date.fromisoformat(r["TimePeriod"]["Start"])
        amt = r.get("Total", {}).get("UnblendedCost", {})
        if amt and amt.get("Unit", "USD") != "USD":
            raise CostError(f"AWS cost in {amt.get('Unit')}, expected USD")
        out[d] = out.get(d, 0.0) + float(amt.get("Amount", 0) or 0)
    return out


# ---------------------------------------------------------------- the plan --
def plan_at(plan, day):
    pts = sorted(plan["cumulative_plan"], key=lambda p: p["day"])
    if day <= pts[0]["day"]:
        return pts[0]["usd"]
    for a, b in zip(pts, pts[1:]):
        if a["day"] <= day <= b["day"]:
            return a["usd"] + (b["usd"] - a["usd"]) * (day - a["day"]) / (b["day"] - a["day"])
    return pts[-1]["usd"]


def alerts_due(azure_cumulative, plan):
    """The Azure budget alerts that must have fired for this actual cost:
    the same rule Azure applies (actual >= threshold % of the amount), with
    the whole percents the budget holds (modules/cost-guardrails)."""
    amount = plan["azure_budget_usd"]
    return [p for p in plan["azure_alert_percents"] if azure_cumulative >= round(p / 100 * amount, 2)]


def build_report(azure, aws, start, end, plan):
    days, rows = (end - start).days + 1, []
    cum = cum_az = 0.0
    for i in range(days):
        d = start + dt.timedelta(days=i)
        a, w = azure.get(d, 0.0), aws.get(d, 0.0)
        cum += a + w
        cum_az += a
        rows.append({"day": i, "date": d.isoformat(), "azure": round(a, 2), "aws": round(w, 2),
                     "cumulative": round(cum, 2), "plan": round(plan_at(plan, i), 2),
                     "over_plan": round(cum - plan_at(plan, i), 2)})
    last = rows[-1] if rows else {"day": 0, "cumulative": 0.0}
    verdicts = []
    mr = plan["money_rule"]
    limit = plan_at(plan, last["day"]) + mr["margin_usd"]
    if last["day"] <= mr["until_day"] and last["cumulative"] > limit:
        verdicts.append(f"MONEY RULE: ${last['cumulative']:.2f} > ${limit:.2f} (plan + ${mr['margin_usd']}) on day {last['day']}. {mr['say']}")
    if last["cumulative"] > plan["guard_usd"]:
        verdicts.append(f"GUARD BROKEN: ${last['cumulative']:.2f} > ${plan['guard_usd']}")
    return {"rows": rows, "azure_cumulative": round(cum_az, 2),
            "alerts_due_percent": alerts_due(cum_az, plan), "verdicts": verdicts}


def to_markdown(rep):
    lines = ["| Day | Date | Azure $ | AWS $ | Total so far $ | Plan $ | Over plan $ |",
             "|---|---|---|---|---|---|---|"]
    for r in rep["rows"]:
        lines.append(f"| {r['day']} | {r['date']} | {r['azure']:.2f} | {r['aws']:.2f} | "
                     f"{r['cumulative']:.2f} | {r['plan']:.2f} | {r['over_plan']:+.2f} |")
    due = ", ".join(f"{p} %" for p in rep["alerts_due_percent"]) or "none"
    lines += ["", f"Azure budget alerts that should have fired by now: {due}.",
              "Cost data is 8 to 24 hours late: the last row is not final. A budget is an alarm, not a stop."]
    lines += [f"**{v}**" for v in rep["verdicts"]]
    return "\n".join(lines)


# ---------------------------------------------------------------- fetching --
def run(cmd):
    p = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if p.returncode != 0:
        raise CostError(f"{cmd[0]} failed: {p.stderr.strip()[:300]}")
    return p.stdout


def fetch_azure(sub, start, end, opener=urllib.request.urlopen):
    tok = run(["az", "account", "get-access-token", "--resource", "https://management.azure.com",
               "--query", "accessToken", "-o", "tsv", "--only-show-errors"]).strip()
    body = {"type": "ActualCost", "timeframe": "Custom",
            "timePeriod": {"from": f"{start}T00:00:00Z", "to": f"{end}T23:59:59Z"},
            "dataset": {"granularity": "Daily",
                        "aggregation": {"totalCost": {"name": "Cost", "function": "Sum"}}}}
    url = (f"https://management.azure.com/subscriptions/{sub}/providers/"
           f"Microsoft.CostManagement/query?api-version={API_VERSION}")
    req = urllib.request.Request(url, data=json.dumps(body).encode(), method="POST",
                                 headers={"Authorization": f"Bearer {tok}", "Content-Type": "application/json"})
    with opener(req, timeout=60) as resp:
        return json.load(resp)


def fetch_aws(profile, start, end):
    # End is exclusive in Cost Explorer.
    cmd = ["aws", "ce", "get-cost-and-usage", "--time-period",
           f"Start={start},End={end + dt.timedelta(days=1)}", "--granularity", "DAILY",
           "--metrics", "UnblendedCost", "--output", "json"]
    if profile:
        cmd += ["--profile", profile]
    return json.loads(run(cmd))


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--start", required=True, help="Day 0, YYYY-MM-DD")
    ap.add_argument("--end", help="last day, YYYY-MM-DD (default: today UTC)")
    ap.add_argument("--subscription", help="Azure subscription id")
    ap.add_argument("--azure-file")
    ap.add_argument("--aws", action="store_true", help="also ask Cost Explorer ($0.01 per run)")
    ap.add_argument("--aws-profile", default="idlab-admin")
    ap.add_argument("--aws-file")
    ap.add_argument("--plan", default=os.path.join(HERE, "plan.json"))
    ap.add_argument("--json", action="store_true", help="print JSON, not Markdown")
    a = ap.parse_args(argv)
    try:
        start = dt.date.fromisoformat(a.start)
        end = dt.date.fromisoformat(a.end) if a.end else dt.datetime.now(dt.timezone.utc).date()
        if end < start:
            raise CostError("--end is before --start")
        with open(a.plan, encoding="utf-8") as fh:
            plan = json.load(fh)
        if a.azure_file:
            with open(a.azure_file, encoding="utf-8") as fh:
                azure = parse_azure(json.load(fh))
        elif a.subscription:
            azure = parse_azure(fetch_azure(a.subscription, start, end))
        else:
            raise CostError("give --subscription or --azure-file")
        aws = {}
        if a.aws_file:
            with open(a.aws_file, encoding="utf-8") as fh:
                aws = parse_aws(json.load(fh))
        elif a.aws:
            print("note: one Cost Explorer request, $0.01", file=sys.stderr)
            aws = parse_aws(fetch_aws(a.aws_profile, start, end))
        rep = build_report(azure, aws, start, end, plan)
        print(json.dumps(rep, indent=1) if a.json else to_markdown(rep))
        return 1 if rep["verdicts"] else 0
    except (CostError, ValueError, KeyError, OSError, json.JSONDecodeError) as e:
        print(f"spend_by_day.py: {e}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
