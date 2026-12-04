"""
Fetch StatCan time series by vector ID.

Pulls every series listed in config/dashboard_series.yaml in a single
getBulkVectorDataByRange call (full history, a few MB) instead of downloading
whole tables, which for the Labour Force Survey run to hundreds of MB.
"""

import logging
from pathlib import Path
from typing import Dict, Optional

import pandas as pd
import requests
import yaml

logger = logging.getLogger(__name__)

DEFAULT_CONFIG = Path(__file__).parent.parent / "config" / "dashboard_series.yaml"


def load_series_config(config_path: Optional[Path] = None) -> dict:
    with open(config_path or DEFAULT_CONFIG, "r") as f:
        return yaml.safe_load(f)


def fetch_vectors(config: dict, timeout: int = 180) -> Dict[str, pd.Series]:
    """
    Return {series_key: pd.Series} indexed by reference-period Timestamp.

    Raises if any configured vector comes back missing or empty, so a silent
    StatCan change can't publish a dashboard with a hole in it.
    """
    series_cfg = config["series"]
    by_vector = {int(v["vector"]): k for k, v in series_cfg.items()}

    url = f"{config['statcan_wds']}/getBulkVectorDataByRange"
    payload = {
        "vectorIds": [str(v) for v in by_vector],
        "startDataPointReleaseDate": "1900-01-01T00:00",
        "endDataPointReleaseDate": "2100-01-01T00:00",
    }
    logger.info("Fetching %d StatCan vectors", len(by_vector))
    resp = requests.post(url, json=payload, timeout=timeout)
    resp.raise_for_status()

    out: Dict[str, pd.Series] = {}
    for item in resp.json():
        if item.get("status") != "SUCCESS":
            continue
        obj = item["object"]
        key = by_vector.get(int(obj["vectorId"]))
        if key is None:
            continue
        points = [
            (p["refPer"], p["value"])
            for p in obj.get("vectorDataPoint", [])
            if p.get("value") is not None
        ]
        if not points:
            continue
        idx = pd.to_datetime([p[0] for p in points])
        out[key] = pd.Series([float(p[1]) for p in points], index=idx, name=key).sort_index()

    missing = sorted(set(series_cfg) - set(out))
    if missing:
        raise RuntimeError(f"StatCan returned no data for: {', '.join(missing)}")
    return out
