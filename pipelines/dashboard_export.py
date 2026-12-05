#!/usr/bin/env python3
"""
Build dashboard/data.json for the Canadian macro dashboard.

Pulls inflation, jobs, wages, productivity and GDP series from Statistics Canada
(see config/dashboard_series.yaml), derives the growth rates the charts need,
and writes one compact JSON file that dashboard/index.html renders with D3.

Usage:
    python pipelines/dashboard_export.py [--output dashboard/data.json]
"""

import argparse
import json
import logging
import math
import sys
from datetime import datetime, timezone
from pathlib import Path

import pandas as pd

sys.path.insert(0, str(Path(__file__).parent.parent))
from src.statcan_vectors import fetch_vectors, load_series_config  # noqa: E402

logging.basicConfig(level=logging.INFO, format="%(asctime)s - %(levelname)s - %(message)s")
logger = logging.getLogger("dashboard_export")

ROOT = Path(__file__).parent.parent
DEFAULT_OUTPUT = ROOT / "dashboard" / "data.json"

# Canadian recessions, monthly, approximately per the C.D. Howe Institute
# Business Cycle Council. Used only for background shading.
RECESSIONS = [
    ["1980-02", "1980-06"],
    ["1981-07", "1982-10"],
    ["1990-04", "1992-04"],
    ["2008-11", "2009-05"],
    ["2020-03", "2020-04"],
]

COMPONENTS = [
    "cpi_shelter", "cpi_rent", "cpi_mortgage", "cpi_food", "cpi_restaurants",
    "cpi_transport", "cpi_gasoline", "cpi_energy", "cpi_household", "cpi_clothing",
    "cpi_health", "cpi_recreation", "cpi_alcohol", "cpi_goods", "cpi_services",
    "cpi_ex_food_energy",
]
PROVINCES = ["NL", "PE", "NS", "NB", "QC", "ON", "MB", "SK", "AB", "BC"]


# --------------------------------------------------------------------------- helpers
def monthly_key(ts: pd.Timestamp) -> str:
    return ts.strftime("%Y-%m")


def quarterly_key(ts: pd.Timestamp) -> str:
    return f"{ts.year}-Q{(ts.month - 1) // 3 + 1}"


def pairs(s: pd.Series, since: str = None, digits: int = 2, quarterly: bool = False):
    """Series -> [[period, value], ...], dropping NaNs."""
    s = s.dropna()
    if since:
        s = s[s.index >= pd.Timestamp(since)]
    key = quarterly_key if quarterly else monthly_key
    return [[key(i), round(float(v), digits)] for i, v in s.items() if math.isfinite(v)]


def yoy(s: pd.Series, periods: int = 12) -> pd.Series:
    return (s / s.shift(periods) - 1) * 100


def pct(s: pd.Series) -> pd.Series:
    return (s / s.shift(1) - 1) * 100


def annualized(s: pd.Series, periods: int, per_year: int) -> pd.Series:
    return ((s / s.shift(periods)) ** (per_year / periods) - 1) * 100


def regular(s: pd.Series, freq: str) -> pd.Series:
    """Reindex onto a regular calendar so shift(n) means n periods, not n rows."""
    return s.asfreq(freq)


def last(s: pd.Series, quarterly: bool = False):
    s = s.dropna()
    key = quarterly_key if quarterly else monthly_key
    return {"period": key(s.index[-1]), "value": round(float(s.iloc[-1]), 2)}


def value_at(s: pd.Series, offset: int):
    """Value `offset` periods before the latest observation (0 = latest)."""
    s = s.dropna()
    return round(float(s.iloc[-1 - offset]), 2) if len(s) > offset else None


# --------------------------------------------------------------------------- sections
def build_inflation(d, labels):
    cpi = regular(d["cpi_all"], "MS")
    cpi_yoy = yoy(cpi)
    sa = regular(d["cpi_all_sa"], "MS")
    sa_mom = pct(sa)
    sa_3m = annualized(sa, 3, 12)

    core = {k: regular(d[k], "MS") for k in ("core_trim", "core_median", "core_common")}

    components = []
    for k in COMPONENTS:
        s = yoy(regular(d[k], "MS"))
        components.append({
            "key": k,
            "label": labels[k],
            "latest": value_at(s, 0),
            "year_ago": value_at(s, 12),
            "series": pairs(s, since="2015-01-01"),
        })

    provinces = []
    for p in PROVINCES:
        s = yoy(regular(d[f"cpi_prov_{p}"], "MS"))
        provinces.append({
            "code": p,
            "label": labels[f"cpi_prov_{p}"],
            "latest": value_at(s, 0),
            "year_ago": value_at(s, 12),
            "series": pairs(s, since="2015-01-01"),
        })

    # Consecutive months of year-over-year inflation above the 2% target
    streak = 0
    for v in reversed(cpi_yoy.dropna().tolist()):
        if v > 2:
            streak += 1
        else:
            break

    return {
        "latest": monthly_key(cpi.dropna().index[-1]),
        "tiles": {
            "yoy": last(cpi_yoy),
            "mom_sa": last(sa_mom),
            "ann_3m": last(sa_3m),
            "core_trim": last(core["core_trim"]),
            "core_median": last(core["core_median"]),
            "months_above_2": streak,
        },
        "yoy": pairs(cpi_yoy),
        "mom_sa": pairs(sa_mom, since="1992-01-01"),
        "ann_3m": pairs(sa_3m, since="1992-01-01"),
        "core": {k: pairs(v, since="1990-01-01") for k, v in core.items()},
        "components": components,
        "provinces": provinces,
    }


def build_jobs(d, labels):
    emp = regular(d["lfs_employment"], "MS")
    change = emp.diff()  # thousands
    ft_change = regular(d["lfs_fulltime"], "MS").diff()
    pt_change = regular(d["lfs_parttime"], "MS").diff()
    ur = regular(d["lfs_unemp_rate"], "MS")

    provinces = []
    for p in PROVINCES:
        s = regular(d[f"lfs_unemp_prov_{p}"], "MS")
        provinces.append({
            "code": p,
            "label": labels[f"lfs_unemp_prov_{p}"],
            "latest": value_at(s, 0),
            "year_ago": value_at(s, 12),
        })

    return {
        "latest": monthly_key(emp.dropna().index[-1]),
        "tiles": {
            "unemp_rate": last(ur),
            "unemp_rate_prev": value_at(ur, 1),
            "jobs_change": last(change),
            "jobs_change_3m_avg": round(float(change.dropna().iloc[-3:].mean()), 1),
            "emp_rate": last(regular(d["lfs_emp_rate"], "MS")),
            "part_rate": last(regular(d["lfs_part_rate"], "MS")),
            "prime_emp_rate": last(regular(d["lfs_prime_emp_rate"], "MS")),
            "youth_unemp": last(regular(d["lfs_youth_unemp"], "MS")),
        },
        "unemp_rate": pairs(ur, digits=1),
        "youth_unemp": pairs(regular(d["lfs_youth_unemp"], "MS"), digits=1),
        "emp_rate": pairs(regular(d["lfs_emp_rate"], "MS"), digits=1),
        "part_rate": pairs(regular(d["lfs_part_rate"], "MS"), digits=1),
        "prime_emp_rate": pairs(regular(d["lfs_prime_emp_rate"], "MS"), digits=1),
        "change": pairs(change, since="2015-01-01", digits=1),
        "change_ft": pairs(ft_change, since="2015-01-01", digits=1),
        "change_pt": pairs(pt_change, since="2015-01-01", digits=1),
        "provinces": provinces,
    }


def build_wages(d):
    wage = regular(d["wage_avg_hourly"], "MS")
    wage_yoy = yoy(wage)
    cpi_yoy = yoy(regular(d["cpi_all"], "MS"))
    both = pd.concat([wage_yoy, cpi_yoy], axis=1, keys=["w", "c"]).dropna()
    real = both["w"] - both["c"]
    return {
        "latest": monthly_key(wage.dropna().index[-1]),
        "tiles": {
            "avg_hourly": last(wage),
            "wage_yoy": last(wage_yoy),
            "real_wage_gap": last(real),
        },
        "wage_yoy": pairs(wage_yoy, since="1998-01-01"),
        "cpi_yoy": pairs(cpi_yoy, since="1998-01-01"),
        "real_gap": pairs(real, since="1998-01-01"),
    }


def build_productivity(d):
    q = {k: regular(d[k], "QS") for k in
         ("prod_labour", "prod_real_gdp", "prod_hours", "prod_ulc", "prod_comp_hour", "prod_labour_share")}
    prod_qoq_ann = annualized(q["prod_labour"], 1, 4)
    prod_yoy = yoy(q["prod_labour"], 4)
    ulc_yoy = yoy(q["prod_ulc"], 4)
    comp_yoy = yoy(q["prod_comp_hour"], 4)

    # Core inflation averaged to quarters, to sit next to unit labour cost growth
    trim_q = regular(d["core_trim"], "MS").resample("QS").mean()

    # Rebase the three index lines to 2019 Q4 = 100 so the pandemic and the
    # recovery read cleanly from a common pre-COVID starting point.
    base = pd.Timestamp("2019-10-01")
    rebased = {k: q[k] / q[k].loc[base] * 100 for k in ("prod_labour", "prod_real_gdp", "prod_hours")}

    gdp = regular(d["gdp_all"], "MS")
    gdp_mom = pct(gdp)
    gdp_yoy = yoy(gdp)

    return {
        "latest": quarterly_key(q["prod_labour"].dropna().index[-1]),
        "gdp_latest": monthly_key(gdp.dropna().index[-1]),
        "tiles": {
            "prod_qoq_ann": last(prod_qoq_ann, quarterly=True),
            "prod_yoy": last(prod_yoy, quarterly=True),
            "ulc_yoy": last(ulc_yoy, quarterly=True),
            "gdp_mom": last(gdp_mom),
            "gdp_yoy": last(gdp_yoy),
        },
        "index_2019q4": {k: pairs(v, since="2010-01-01", quarterly=True) for k, v in rebased.items()},
        "index_long": {k: pairs(q[k], quarterly=True) for k in ("prod_labour", "prod_real_gdp", "prod_hours")},
        "prod_qoq_ann": pairs(prod_qoq_ann, since="2000-01-01", quarterly=True),
        "prod_yoy": pairs(prod_yoy, quarterly=True),
        "ulc_yoy": pairs(ulc_yoy, since="1992-01-01", quarterly=True),
        "comp_yoy": pairs(comp_yoy, since="1992-01-01", quarterly=True),
        "core_trim_q": pairs(trim_q, since="1992-01-01", quarterly=True),
        "labour_share": pairs(q["prod_labour_share"], quarterly=True),
        "gdp_mom": pairs(gdp_mom, since="2015-01-01"),
        "gdp_yoy": pairs(gdp_yoy, since="1998-01-01"),
    }


def build_payload(d, config):
    labels = {k: v["label"] for k, v in config["series"].items()}
    sources = sorted({v["table"] for v in config["series"].values()})
    return {
        "meta": {
            "generated": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%MZ"),
            "source": "Statistics Canada",
            "tables": sources,
        },
        "recessions": RECESSIONS,
        "inflation": build_inflation(d, labels),
        "jobs": build_jobs(d, labels),
        "wages": build_wages(d),
        "productivity": build_productivity(d),
    }


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[1])
    ap.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    args = ap.parse_args()

    config = load_series_config()
    data = fetch_vectors(config)
    payload = build_payload(data, config)

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(payload, separators=(",", ":")))
    kb = args.output.stat().st_size / 1024
    logger.info("Wrote %s (%.0f KB)", args.output, kb)

    inf, jobs, prod = payload["inflation"], payload["jobs"], payload["productivity"]
    print(f"CPI {inf['latest']}: {inf['tiles']['yoy']['value']}% y/y, "
          f"core trim {inf['tiles']['core_trim']['value']}%")
    print(f"LFS {jobs['latest']}: unemployment {jobs['tiles']['unemp_rate']['value']}%, "
          f"jobs {jobs['tiles']['jobs_change']['value']:+.1f}k")
    print(f"Productivity {prod['latest']}: {prod['tiles']['prod_qoq_ann']['value']}% q/q ann., "
          f"ULC {prod['tiles']['ulc_yoy']['value']}% y/y")


if __name__ == "__main__":
    main()
