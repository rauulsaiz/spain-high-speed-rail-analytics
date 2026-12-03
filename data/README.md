# Data

Raw files are **not committed** (`data/raw/**` is git-ignored). Download them and put each one in the folder listed below.

| Source | Download | Target folder | Expected files |
|--------|----------|---------------|----------------|
| A – Kaggle Renfe ticket prices (2019) | https://www.kaggle.com/thegurusteam/spanish-high-speed-rail-system-ticket-pricing | `data/raw/kaggle_renfe/` | `*.csv` |
| A' – Zenodo Renfe Madrid–Barcelona 2019 *(optional)* | https://zenodo.org/records/18466145 | `data/raw/zenodo_renfe/` | `*.csv` |
| B – CNMCData quarterly passengers by corridor/operator | https://data.cnmc.es | `data/raw/cnmc/` | `*.csv` |
| C – GTFS Renfe | https://nap.transportes.gob.es | `data/raw/gtfs/renfe/` | unzipped GTFS `*.txt` |
| C – GTFS Iryo | https://nap.transportes.gob.es | `data/raw/gtfs/iryo/` | unzipped GTFS `*.txt` |
| C – GTFS Ouigo | https://nap.transportes.gob.es | `data/raw/gtfs/ouigo/` | unzipped GTFS `*.txt` |

## Reference data

`reference/corridor_mapping.csv` is a hand-maintained table that links the same corridor across all three sources:

| Column | Meaning |
|--------|---------|
| `kaggle_route` | origin–destination pair as it appears in the Kaggle data |
| `cnmc_corridor` | corridor name used by CNMC |
| `gtfs_origin_stop` | GTFS `stop_id` of the origin station |
| `gtfs_dest_stop` | GTFS `stop_id` of the destination station |
| `corridor_key` | the project's canonical corridor key (e.g. `MAD-BCN`) |

It will be filled in after EDA.
