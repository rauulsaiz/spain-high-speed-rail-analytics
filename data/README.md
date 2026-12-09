# Data

Raw files are **not committed** (`data/raw/**` is git-ignored). Download them and put each one in the folder listed below. `scripts/load_raw.py` loads them all into the `raw` schema.

| Source | Download | Target folder | Expected files |
|--------|----------|---------------|----------------|
| Kaggle – Renfe ticket prices (2019) | https://www.kaggle.com/thegurusteam/spanish-high-speed-rail-system-ticket-pricing | `data/raw/kaggle_renfe/` | `archive.zip` (contains `thegurus-opendata-renfe-trips.csv`, 7.8 GB) |
| CNMCData – rail market indicators | https://data.cnmc.es | `data/raw/cnmc/` | `ds_24406_1.csv` (quarterly indicators by corridor and company, 2016 →), `ds_24408_1.csv` (seats and passengers), `ds_24409_1.csv` (quarterly average fare by route and company), `ds_24410_1.csv` (monthly average fare, Nov 2022 →) |
| NAP – Renfe high-speed GTFS | https://nap.transportes.gob.es | `data/raw/gtfs/renfe/` | `*_RENFE_AVLD.zip` (the latest is used) |
| NAP – MERITS timetable dump (Renfe, Iryo, Ouigo) | https://nap.transportes.gob.es | `data/raw/gtfs/ouigo/` | the zip with the `SKDUPD` / `TSDUPD` files (the newest is used) |

The MERITS dump is converted first: `python scripts/merits_to_csv.py` writes `data/processed/merits_services.csv` (services on the five Madrid corridors), which `load_raw.py` then loads. Iryo publishes no separate GTFS feed: its timetables come from MERITS.

A Zenodo extract of the same Renfe 2019 scrape (https://zenodo.org/records/18466145) was used once to cross-check Kaggle row counts during profiling (see `docs/data_profile.md`); the pipeline does not need it.

## Reference data

`reference/corridor_mapping.csv` is a hand-maintained table that links the same corridor across all sources (Kaggle routes, CNMC corridors and routes, timetable stations) to the project's `corridor_key` (e.g. `MAD-BCN`). It is loaded into `raw.ref_corridor_mapping` and feeds `mart.dim_corridor`.
