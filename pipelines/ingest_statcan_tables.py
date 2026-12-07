#!/usr/bin/env python3
"""
Land whole Statistics Canada tables as Parquet, the raw layer for analytics/.

For each table in config/statcan_tables.yaml this writes, under
data/raw/statcan/<name>/:

    current.parquet    every row of the table, all columns as text, plus
                       _pid, _release_time and _loaded_at
    members.parquet    the table's dimensions and members (ids, parents,
                       classification codes) from getCubeMetadata
    archive/           the previous current.parquet, renamed to its release
                       date, whenever StatCan publishes a newer release

A table is only downloaded when StatCan's release time differs from the one
already landed, so reruns are cheap. Keeping superseded releases is what makes
revisions visible later: seasonally adjusted history is rewritten every January.

Usage:
    python pipelines/ingest_statcan_tables.py                 # all tables
    python pipelines/ingest_statcan_tables.py --only 14100289 # one table
    python pipelines/ingest_statcan_tables.py --force         # ignore release check
"""

import argparse
import logging
import shutil
import sys
import tempfile
import zipfile
from datetime import datetime, timezone
from pathlib import Path

import duckdb
import requests
import yaml

logging.basicConfig(level=logging.INFO, format="%(asctime)s - %(levelname)s - %(message)s")
logger = logging.getLogger("ingest_statcan_tables")

ROOT = Path(__file__).resolve().parent.parent
CONFIG = ROOT / "config" / "statcan_tables.yaml"
RAW = ROOT / "data" / "raw" / "statcan"


def load_config(path: Path = CONFIG) -> dict:
    with open(path, "r") as f:
        return yaml.safe_load(f)


def cube_metadata(wds: str, pid: int) -> dict:
    resp = requests.post(f"{wds}/getCubeMetadata", json=[{"productId": pid}], timeout=120)
    resp.raise_for_status()
    item = resp.json()[0]
    if item.get("status") != "SUCCESS":
        raise RuntimeError(f"getCubeMetadata failed for {pid}: {item}")
    meta = item["object"]
    # archiveStatusCode 2 = current; 1 = archived (StatCan appends ", inactive" to the title)
    if str(meta.get("archiveStatusCode")) != "2":
        raise RuntimeError(
            f"Table {pid} is no longer active ({meta.get('cubeTitleEn')}). "
            "Find its replacement and update config/statcan_tables.yaml."
        )
    return meta


def landed_release(parquet: Path):
    if not parquet.exists():
        return None
    con = duckdb.connect()
    try:
        row = con.execute(
            f"select any_value(_release_time) from read_parquet('{parquet}')"
        ).fetchone()
    finally:
        con.close()
    return row[0] if row else None


def download_csv(wds: str, pid: int, workdir: Path) -> Path:
    """Download the full-table zip and return the path of the extracted data CSV."""
    resp = requests.get(f"{wds}/getFullTableDownloadCSV/{pid}/en", timeout=60)
    resp.raise_for_status()
    body = resp.json()
    if body.get("status") != "SUCCESS":
        raise RuntimeError(f"getFullTableDownloadCSV failed for {pid}: {body}")
    url = body["object"]

    zip_path = workdir / f"{pid}.zip"
    with requests.get(url, stream=True, timeout=600) as r:
        r.raise_for_status()
        with open(zip_path, "wb") as f:
            for chunk in r.iter_content(chunk_size=1 << 20):
                f.write(chunk)
    logger.info("  downloaded %.1f MB", zip_path.stat().st_size / 1e6)

    with zipfile.ZipFile(zip_path) as z:
        names = [n for n in z.namelist() if n.endswith(".csv") and not n.endswith("_MetaData.csv")]
        if len(names) != 1:
            raise RuntimeError(f"Expected one data CSV in {url}, found {names}")
        # Extract by basename so a crafted archive path cannot escape workdir
        csv_path = workdir / Path(names[0]).name
        with z.open(names[0]) as src, open(csv_path, "wb") as dst:
            shutil.copyfileobj(src, dst, length=1 << 20)
    zip_path.unlink()
    return csv_path


def write_members(meta: dict, pid: int, out: Path) -> int:
    """Flatten the cube's dimensions and members into one Parquet file."""
    rows = []
    for dim in meta.get("dimension", []):
        for m in dim.get("member", []):
            rows.append((
                pid,
                dim.get("dimensionPositionId"),
                dim.get("dimensionNameEn"),
                m.get("memberId"),
                m.get("parentMemberId"),
                m.get("memberNameEn"),
                m.get("classificationCode"),
                m.get("classificationTypeCode"),
                m.get("geoLevel"),
                m.get("vintage"),
                m.get("terminated"),
                m.get("memberUomCode"),
            ))
    con = duckdb.connect()
    con.execute("""
        create table members (
            pid integer, dimension_position integer, dimension_name varchar,
            member_id integer, parent_member_id integer, member_name varchar,
            classification_code varchar, classification_type_code varchar,
            geo_level integer, vintage integer, terminated integer, member_uom_code integer
        )
    """)
    con.executemany("insert into members values (?,?,?,?,?,?,?,?,?,?,?,?)", rows)
    con.execute(f"copy members to '{out}' (format parquet, compression zstd)")
    con.close()
    return len(rows)


def land_table(wds: str, table: dict, force: bool = False) -> dict:
    pid, name = int(table["pid"]), table["name"]
    out_dir = RAW / name
    current = out_dir / "current.parquet"
    logger.info("%s (%s)", pid, name)

    meta = cube_metadata(wds, pid)
    release = meta["releaseTime"]
    previous = landed_release(current)
    if previous == release and not force:
        logger.info("  already at release %s, skipping", release)
        return {"pid": pid, "name": name, "release": release, "status": "unchanged"}

    out_dir.mkdir(parents=True, exist_ok=True)
    loaded_at = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    with tempfile.TemporaryDirectory(dir=out_dir, prefix="_tmp_") as tmp:
        tmp = Path(tmp)
        csv_path = download_csv(wds, pid, tmp)
        staged = tmp / "current.parquet"
        con = duckdb.connect()
        con.execute(f"set temp_directory = '{tmp}'")
        # all_varchar: this is the raw layer, typing happens in dbt staging.
        con.execute(f"""
            copy (
                select
                    *,
                    {pid} as _pid,
                    '{release}' as _release_time,
                    '{loaded_at}' as _loaded_at
                from read_csv('{csv_path}', header = true, all_varchar = true)
            ) to '{staged}' (format parquet, compression zstd)
        """)
        rows = con.execute(f"select count(*) from read_parquet('{staged}')").fetchone()[0]
        con.close()
        if rows == 0:
            raise RuntimeError(f"Table {pid} came back empty")

        if current.exists() and previous and previous != release:
            archive = out_dir / "archive"
            archive.mkdir(exist_ok=True)
            current.rename(archive / f"{previous[:10]}.parquet")
        staged.replace(current)

    members = write_members(meta, pid, out_dir / "members.parquet")
    logger.info("  landed %s rows, %d members, release %s (%.1f MB)",
                f"{rows:,}", members, release, current.stat().st_size / 1e6)
    return {"pid": pid, "name": name, "release": release, "status": "landed", "rows": rows}


def main():
    ap = argparse.ArgumentParser(description="Land StatCan tables as Parquet")
    ap.add_argument("--only", type=int, nargs="*", help="Only these product ids")
    ap.add_argument("--force", action="store_true", help="Download even if the release is unchanged")
    args = ap.parse_args()

    config = load_config()
    tables = [t for t in config["tables"] if not args.only or int(t["pid"]) in args.only]
    if not tables:
        sys.exit("No matching tables in config/statcan_tables.yaml")

    results = [land_table(config["statcan_wds"], t, force=args.force) for t in tables]
    # dbt's DuckDB file lives here; DuckDB will not create the folder itself.
    (ROOT / "data" / "warehouse").mkdir(parents=True, exist_ok=True)
    for r in results:
        print(f"{r['pid']}  {r['name']:<28} {r['status']:<10} release {r['release']}")


if __name__ == "__main__":
    main()
