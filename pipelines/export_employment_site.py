#!/usr/bin/env python3
"""
Write dashboard/employment.json from the dbt report models.

This step only serializes. Every number comes from the `reports` schema in
data/warehouse/macro.duckdb (built by `dbt build` in analytics/), so anything
the page shows is defined and tested in dbt rather than here or in the browser.

Layout of the file:

    months       ["1976-01", ...]            shared time axis
    series       {geography: {measure: [...]}} one value per month, null if none
    industries   {geography: [{...}, ...]}   latest month, one object per industry
    geographies, recessions, meta

Usage (run with the analytics environment):
    analytics/.venv/bin/python pipelines/export_employment_site.py
"""

import argparse
import json
import math
from datetime import datetime, timezone
from pathlib import Path

import duckdb
import yaml

ROOT = Path(__file__).resolve().parent.parent
WAREHOUSE = ROOT / "data" / "warehouse" / "macro.duckdb"
DEFAULT_OUTPUT = ROOT / "dashboard" / "employment.json"
TABLES_CONFIG = ROOT / "config" / "statcan_tables.yaml"

# Monthly report models, all at the grain geography_code x ref_month.
MONTHLY_REPORTS = [
    "rpt_employment__headline",
    "rpt_employment__demographics",
    "rpt_employment__class_of_worker",
]
KEYS = {"geography_code", "ref_month"}


def clean(value):
    """JSON-safe scalar: NaN becomes null, floats lose binary noise."""
    if value is None:
        return None
    if isinstance(value, float):
        return None if math.isnan(value) else round(value, 2)
    return value


def rows_as_dicts(con, sql):
    cursor = con.execute(sql)
    names = [d[0] for d in cursor.description]
    return [dict(zip(names, row)) for row in cursor.fetchall()]


def build_payload(con) -> dict:
    months = [r[0] for r in con.execute(
        "select strftime(ref_month, '%Y-%m') from marts.dim_month order by ref_month"
    ).fetchall()]
    position = {m: i for i, m in enumerate(months)}

    geographies = rows_as_dicts(con, """
        select geography_code as code, geography_name as name, geography_level as level
        from marts.dim_geography
        order by sort_order
    """)

    series = {g["code"]: {} for g in geographies}
    for report in MONTHLY_REPORTS:
        rows = rows_as_dicts(con, f"""
            select * replace (strftime(ref_month, '%Y-%m') as ref_month)
            from reports.{report}
        """)
        measures = [c for c in rows[0] if c not in KEYS]
        for geo in series:
            for measure in measures:
                series[geo][measure] = [None] * len(months)
        for row in rows:
            i = position[row["ref_month"]]
            for measure in measures:
                series[row["geography_code"]][measure][i] = clean(row[measure])

    industries = {g["code"]: [] for g in geographies}
    for row in rows_as_dicts(con, """
        select * exclude (ref_month)
        from reports.rpt_employment__industry_latest
        order by geography_code, sort_order
    """):
        geo = row.pop("geography_code")
        industries[geo].append({k: clean(v) for k, v in row.items()})

    recessions = [list(r) for r in con.execute("""
        select strftime(recession_start, '%Y-%m'), strftime(recession_end, '%Y-%m'), label
        from seeds.recessions
        order by recession_start
    """).fetchall()]

    latest_month, released_at = con.execute("""
        select strftime(max(ref_month), '%Y-%m'), strftime(max(released_at), '%Y-%m-%dT%H:%M')
        from marts.fct_labour_force_monthly
    """).fetchone()
    industry_month = con.execute(
        "select strftime(max(ref_month), '%Y-%m') from reports.rpt_employment__industry_latest"
    ).fetchone()[0]

    with open(TABLES_CONFIG, "r") as f:
        tables = [
            {"id": f"{str(t['pid'])[:2]}-{str(t['pid'])[2:4]}-{str(t['pid'])[4:]}", "title": t["title"]}
            for t in yaml.safe_load(f)["tables"]
            if t.get("theme") == "employment"
        ]

    return {
        "meta": {
            "generated": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%MZ"),
            "latest_month": latest_month,
            "industry_month": industry_month,
            "released_at": released_at,
            "source": "Statistics Canada, Labour Force Survey",
            "tables": tables,
        },
        "geographies": geographies,
        "recessions": recessions,
        "months": months,
        "series": series,
        "industries": industries,
    }


def main():
    ap = argparse.ArgumentParser(description="Export the employment page's data")
    ap.add_argument("--warehouse", type=Path, default=WAREHOUSE)
    ap.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    args = ap.parse_args()

    if not args.warehouse.exists():
        raise SystemExit(f"{args.warehouse} not found. Run `dbt build` in analytics/ first.")

    con = duckdb.connect(str(args.warehouse), read_only=True)
    try:
        payload = build_payload(con)
    finally:
        con.close()

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(payload, separators=(",", ":")))
    measures = len(next(iter(payload["series"].values())))
    print(f"Wrote {args.output} ({args.output.stat().st_size / 1024:.0f} KB): "
          f"{len(payload['geographies'])} geographies, {len(payload['months'])} months, "
          f"{measures} measures, latest {payload['meta']['latest_month']}")


if __name__ == "__main__":
    main()
