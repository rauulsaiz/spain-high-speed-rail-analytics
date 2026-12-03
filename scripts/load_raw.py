"""Load every raw source into the `raw` schema (tables must exist: run sql/01_raw first).

Usage:
    python scripts/load_raw.py            # everything
    python scripts/load_raw.py --skip-kaggle
"""
import argparse
from pathlib import Path

from db import ROOT, get_connection
from load_csv import load

RAW = ROOT / "data" / "raw"


def latest(pattern):
    files = sorted(RAW.glob(pattern))
    if not files:
        raise SystemExit(f"No file matches data/raw/{pattern}")
    return files[-1]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--skip-kaggle", action="store_true", help="Skip the 7.8 GB Kaggle file")
    args = ap.parse_args()

    renfe_gtfs = latest("gtfs/renfe/*_RENFE_AVLD.zip")
    jobs = [
        (RAW / "cnmc" / "ds_24406_1.csv", "cnmc_ds24406", None, ";", "utf-8-sig"),
        (RAW / "cnmc" / "ds_24408_1.csv", "cnmc_ds24408", None, ";", "utf-8-sig"),
        (RAW / "cnmc" / "ds_24409_1.csv", "cnmc_ds24409", None, ";", "utf-8-sig"),
        (RAW / "cnmc" / "ds_24410_1.csv", "cnmc_ds24410", None, ";", "utf-8-sig"),
        *[(renfe_gtfs, f"gtfs_renfe_{t}", f"{t}.txt", ",", "utf-8")
          for t in ["agency", "routes", "stops", "trips", "calendar", "calendar_dates", "stop_times"]],
        (ROOT / "data" / "processed" / "merits_services.csv", "merits_services", None, ",", "utf-8"),
        (ROOT / "data" / "reference" / "corridor_mapping.csv", "ref_corridor_mapping", None, ",", "utf-8"),
    ]
    if not args.skip_kaggle:
        jobs.append((RAW / "kaggle_renfe" / "archive.zip", "kaggle_trips", "thegurus-opendata-renfe-trips.csv", ",", "utf-8"))

    conn = get_connection()
    try:
        for path, table, member, delim, enc in jobs:
            load(path, table, member, delim, enc, conn=conn)
    finally:
        conn.close()


if __name__ == "__main__":
    main()
