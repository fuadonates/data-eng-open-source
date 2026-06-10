"""dlt ingestion pipeline for the Our World in Data (OWID) energy dataset.

Loads the public OWID energy CSV (no API key required) into a local DuckDB
database as the raw/bronze layer. dlt handles schema inference, typing and
incremental state, writing to schema ``raw`` in ``data/energy.duckdb``.

Run:
    uv run python ingestion/energy_pipeline.py
"""

from __future__ import annotations

import io
from pathlib import Path

import dlt
import pandas as pd
import requests

# Public OWID energy dataset — one row per (country, year) with ~130 energy
# columns including renewable electricity share, solar/wind/hydro generation.
OWID_ENERGY_CSV = "https://nyc3.digitaloceanspaces.com/owid-public/data/energy/owid-energy-data.csv"
OWID_ENERGY_FALLBACK = (
    "https://raw.githubusercontent.com/owid/energy-data/master/owid-energy-data.csv"
)

PROJECT_ROOT = Path(__file__).resolve().parent.parent
DUCKDB_PATH = PROJECT_ROOT / "data" / "energy.duckdb"
RAW_CACHE = PROJECT_ROOT / "data" / "raw" / "owid-energy-data.csv"


def _download_csv() -> str:
    """Fetch the OWID CSV, caching a local copy under data/raw/."""
    for url in (OWID_ENERGY_CSV, OWID_ENERGY_FALLBACK):
        try:
            resp = requests.get(url, timeout=120)
            resp.raise_for_status()
            RAW_CACHE.parent.mkdir(parents=True, exist_ok=True)
            RAW_CACHE.write_text(resp.text, encoding="utf-8")
            print(f"Downloaded {len(resp.content):,} bytes from {url}")
            return resp.text
        except requests.RequestException as exc:  # noqa: PERF203
            print(f"  source failed ({url}): {exc}")
    if RAW_CACHE.exists():
        print(f"Using cached copy at {RAW_CACHE}")
        return RAW_CACHE.read_text(encoding="utf-8")
    raise RuntimeError("Could not download OWID energy data and no cache exists.")


@dlt.resource(name="energy", write_disposition="replace")
def owid_energy():
    """Yield OWID energy rows as dicts for dlt to load."""
    raw = _download_csv()
    df = pd.read_csv(io.StringIO(raw))
    # Keep rows that represent real countries with an ISO code (drop aggregates
    # like "World", "Africa" which have no iso_code) and a valid year.
    df = df[df["iso_code"].notna() & df["year"].notna()]
    print(f"Yielding {len(df):,} country-year rows")
    yield df.to_dict(orient="records")


def run() -> None:
    pipeline = dlt.pipeline(
        pipeline_name="owid_energy",
        destination=dlt.destinations.duckdb(str(DUCKDB_PATH)),
        dataset_name="raw",
    )
    info = pipeline.run(owid_energy())
    print(info)


if __name__ == "__main__":
    run()
