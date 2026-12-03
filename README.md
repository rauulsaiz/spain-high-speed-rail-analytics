# Spanish High-Speed Rail Competition Analysis

How Renfe, Iryo and Ouigo compete on Spanish high-speed rail since the market opened to competition. The project looks at pricing, market share, load factors and timetable supply.

> **Business question:** *If you were Renfe in 2026, how would you defend your position in the Madrid–Barcelona corridor?*

## Data sources

| ID | Source | Content | Link |
|----|--------|---------|------|
| A  | Kaggle – Spanish High Speed Rail tickets pricing (Renfe) | ~2.6M scraped ticket prices, 2019 | [kaggle.com](https://www.kaggle.com/thegurusteam/spanish-high-speed-rail-system-ticket-pricing) |
| A' | Zenodo – Renfe Madrid–Barcelona 2019 *(optional)* | Ticket prices, Madrid–Barcelona | [zenodo.org](https://zenodo.org/records/18466145) |
| B  | CNMCData | Quarterly passengers by corridor and operator | [data.cnmc.es](https://data.cnmc.es) |
| C  | National Access Point (NAP) – GTFS | Renfe, Iryo and Ouigo timetables | [nap.transportes.gob.es](https://nap.transportes.gob.es) |

[data/README.md](data/README.md) explains where each downloaded file goes.

## Stack

- **PostgreSQL 16** (local): the data warehouse
- **SQL** for every transformation, in layers: raw → staging → mart
- **Power BI Desktop** for the dashboard, built on the `mart` schema
- **Python** only for exploratory analysis (EDA) and data loading (`pandas`, `psycopg2`, `sqlalchemy`)

## Architecture

```
 CSV / GTFS files                PostgreSQL (db: rail)                         Power BI
 ────────────────    ┌──────────┐   ┌──────────────┐   ┌─────────────────┐    ┌───────────┐
 data/raw/**  ─────► │   raw    │──►│   staging    │──►│      mart       │──► │ Dashboard │
 (load_csv.py)       │ as-is    │   │ cleaned,     │   │ star schema:    │    └───────────┘
                     │ copies   │   │ typed,       │   │ 6 dims, 3 facts │
                     └──────────┘   │ standardised │   └────────┬────────┘
                                    └──────────────┘            │
                                                                ▼
                                                    sql/04_analysis (q1–q8)
```

[docs/data_model.md](docs/data_model.md) has the star schema diagram.

## Repository structure

```
data/        raw files (git-ignored) and reference mappings
sql/         00_setup → 01_raw → 02_staging → 03_mart → 04_analysis, plus tests
scripts/     run_sql.py (runs SQL files in order), load_csv.py (COPY into raw)
notebooks/   EDA
powerbi/     connection guide and DAX measures
docs/        data model, findings, dashboard images
```

## How to reproduce

1. **Clone the repo and install the Python dependencies**
   ```bash
   python -m venv .venv
   .venv\Scripts\activate          # Windows  (source .venv/bin/activate on macOS/Linux)
   pip install -r requirements.txt
   ```
2. **Create the database**
   ```bash
   createdb rail
   cp .env.example .env            # then fill in your credentials
   ```
3. **Download the data.** Put each file in its folder as described in [data/README.md](data/README.md).
4. **Create the schemas and raw tables**
   ```bash
   python scripts/run_sql.py sql/00_setup.sql
   python scripts/run_sql.py sql/01_raw
   ```
5. **Load the raw files**
   ```bash
   python scripts/load_csv.py data/raw/kaggle_renfe/<file>.csv kaggle_ticket_prices
   # ...and so on for CNMC and GTFS
   ```
6. **Build the staging and mart layers, then run the tests**
   ```bash
   python scripts/run_sql.py sql/02_staging
   python scripts/run_sql.py sql/03_mart
   python scripts/run_sql.py sql/tests
   ```
7. **Run the analysis queries**
   ```bash
   python scripts/run_sql.py sql/04_analysis
   ```
8. **Open Power BI.** Follow [powerbi/README.md](powerbi/README.md) to connect it.

## Analysis questions

| # | Question |
|---|----------|
| Q1 | How does price rise with booking lead time? |
| Q2 | What premium do Preferente/Flexible carry over Turista/Promo? |
| Q3 | How does price vary by departure time slot and day of week? |
| Q4 | What is the €/minute of travel by train type? |
| Q5 | What is each operator's market share by corridor and quarter? |
| Q6 | What is the load factor (passengers / seats), and how has it changed year over year? |
| Q7 | What is the revenue per passenger-km, indexed to 2019 = 100? |
| Q8 | Where are the supply gaps in the timetable (GTFS), compared with the expensive time slots? |

## Key findings

_To be completed after the analysis. See [docs/findings.md](docs/findings.md)._

## Dashboard

_To be completed. Screenshots and a GIF will go in [docs/img/](docs/img/)._
