# How should Renfe defend Madrid–Barcelona in 2026?

Spain opened high-speed rail to competition in 2021. Ouigo (SNCF) and Iryo (Trenitalia) now run against Renfe on the main corridors. This project combines 2019 ticket prices, CNMC market data and 2026 timetables to answer one business question.

> **Answer:** Renfe should not compete on price all day. It should defend the premium segment in business hours, where it leads, and use the yield management it already practised in 2019 to win back off-peak travellers, instead of ceding the evening to Ouigo.

![Executive summary](docs/img/01_executive_summary.png)

## Key findings

- **The market grew, Renfe did not.** Madrid–Barcelona carried **62 % more passengers** in the last four quarters (Q3 2025–Q2 2026) than in 2019, but Renfe carried **3 % fewer**. Its share fell from 100 % to **59.6 %**.
- **In 2019 Renfe's yield management worked by closing fares, not by raising them.** The Promo fare stayed at €75–85, but the share of trains with no Promo seat left rose from **31 %** (31–60 days before departure) to **76 %** (0–1 days). The cheapest available offer rose by **27 %** (€85.10 → €107.70).
- **Prices fell for everyone.** In April–September 2025, with Renfe AVE's 2019 Promo fare = 100, Renfe AVE priced at **92**, Iryo at **76** and Ouigo at **65** (market average 81).
- **Ouigo owns the evening and fills its trains.** Ouigo offers **56 %** of the seats leaving Madrid–Barcelona from 20:00, against Renfe's 29 %. Its load factor is **88 %** (Renfe 79 %, Iryo 69 %, last four quarters).

All figures come from SQL views and are recomputed by the DAX measures; [docs/findings.md](docs/findings.md) has the details for every question.

## Dashboard

Five pages in Power BI. The summary is fixed on Madrid–Barcelona; the other pages have a corridor selector (Madrid to Barcelona, Seville and Valencia, plus Málaga and Alicante on the market and time-band pages). Titles that depend on the corridor are computed by measures, so they stay true for the selection. [PDF export](docs/dashboard.pdf).

| Market | Price war |
|---|---|
| ![Market](docs/img/02_market.png) | ![Price war](docs/img/03_price_war.png) |
| Share, passengers and load factor by operator since 2018 | Monthly fares by operator, entry and exit dates, 2025 price index vs 2019 |
| **How Renfe competed in 2019** | **Time bands** |
| ![How Renfe competed in 2019](docs/img/04_renfe_2019.png) | ![Time bands](docs/img/05_time_bands.png) |
| Fare and Promo availability by days before departure | Seat share by departure time; train share vs seat share |

## How it's built

**Data sources**

| Source | Content |
|---|---|
| [Kaggle – Renfe ticket prices](https://www.kaggle.com/thegurusteam/spanish-high-speed-rail-system-ticket-pricing) | 38.8 M scraped offers from renfe.com, April–December 2019 → 7.5 M unique available prices |
| [CNMCData](https://data.cnmc.es) | Quarterly passengers, seats, passenger-km and seat-km by corridor and operator (2016 →); revenue by corridor; monthly average fare by brand (Nov 2022 →) |
| [National Access Point (NAP)](https://nap.transportes.gob.es) | MERITS timetable dump (Renfe, Iryo, Ouigo, 2026) and the Renfe high-speed GTFS feed |

**Stack:** PostgreSQL 16 · SQL in layers (raw → staging → mart → analysis → reporting) · star schema with 6 dimensions, 5 fact tables and an operator-entry bridge · 31 automated tests (data quality and reporting vs analysis) · Power BI with DAX measures, saved as a PBIP project (TMDL model and PBIR report in git) · Python only to load files and parse MERITS.

```
 data/raw (CSV, GTFS, MERITS)               PostgreSQL (database: rail)
 ────────────────────────────    ┌───────┐  ┌──────────┐  ┌──────────────────────┐
 merits_to_csv.py ─┐             │  raw  │─►│ staging  │─►│ mart: star schema    │
 load_raw.py ──────┴───────────► │ as-is │  │ cleaned, │  │ 6 dims · 5 facts ·   │
                                 └───────┘  │ typed    │  │ 1 bridge             │
                                            └──────────┘  └──────┬───────────────┘
                                                                  │
                                       ┌──────────────────────────┼─────────────────────┐
                                       ▼                          ▼                     ▼
                              04_analysis              05_reporting             tests (31)
                              v_q1 … v_q8 views        rpt_* views for BI       data quality +
                              (findings.md)            (2 materialized)         rpt_* = v_q* checks
                                                                  │
                                                                  ▼
                                          Power BI (PBIP): import mode, DAX measures,
                                          5-page report → docs/img, docs/dashboard.pdf
```

The star schema is in [docs/data_model.md](docs/data_model.md); the Power BI model, relationships and measures are in [powerbi/README.md](powerbi/README.md).

<details>
<summary>Analysis questions (Q1–Q8)</summary>

| # | Question | Source |
|---|----------|--------|
| Q1 | How do fares and Promo availability change with booking lead time? | Kaggle 2019 |
| Q2 | What premium do Preferente and Flexible carry over Turista Promo? | Kaggle 2019 |
| Q3 | How do fares vary by departure time and weekday? | Kaggle 2019 |
| Q4 | What is the price per minute of travel by train type? | Kaggle 2019 |
| Q5 | What is each operator's market share by corridor and quarter? | CNMC |
| Q6 | What is each operator's load factor (passenger-km / seat-km)? | CNMC |
| Q7 | How do current fares compare with Renfe's 2019 fare, and revenue per passenger-km with 2019? | CNMC + Kaggle |
| Q8 | How are seats spread across time bands by operator? | MERITS + CNMC |

</details>

## Limitations

- **Offered, not paid, prices.** The 2019 prices are the fares offered on renfe.com when the data was scraped, not what passengers paid. CNMC fares are monthly averages per brand, VAT included.
- **No revenue per operator.** CNMC publishes revenue per corridor only, so revenue per passenger-km is for the whole market.
- **2019 baseline on three corridors only.** Of the five corridors, the Kaggle data covers only Madrid–Barcelona, Seville and Valencia; Málaga and Alicante have no 2019 price index.
- **Iryo timetables come only from MERITS.** There is no Iryo GTFS feed; Renfe and Ouigo services are also taken from MERITS for consistency.
- **Seats are estimated.** Timetables have no capacity: seats per train = CNMC seat-km / train-km for the same corridor and operator (Q3 2025–Q2 2026).

## How to reproduce

Requirements: PostgreSQL 16, Python 3, Power BI Desktop (Windows).

1. **Install the Python dependencies**
   ```bash
   python -m venv .venv
   .venv\Scripts\activate          # macOS/Linux: source .venv/bin/activate
   pip install -r requirements.txt
   ```
2. **Create the database and the credentials file**
   ```bash
   createdb rail
   cp .env.example .env            # then fill in PG_USER / PG_PASSWORD
   ```
3. **Download the data** into `data/raw/` as described in [data/README.md](data/README.md).
4. **Create the schemas and raw tables, then load the files**
   ```bash
   python scripts/run_sql.py sql/00_setup.sql
   python scripts/run_sql.py sql/01_raw
   python scripts/merits_to_csv.py   # MERITS dump → data/processed/merits_services.csv
   python scripts/load_raw.py        # every raw file (the Kaggle file is 7.8 GB; --skip-kaggle to skip it)
   ```
5. **Build the warehouse and run the tests**
   ```bash
   python scripts/run_sql.py sql/02_staging
   python scripts/run_sql.py sql/03_mart
   python scripts/run_sql.py sql/04_analysis
   python scripts/run_sql.py sql/05_reporting
   python scripts/run_sql.py sql/tests        # 31 checks; raises an error if any fails
   ```
6. **Open the dashboard.** Open `powerbi/rail_dashboard.pbip` in Power BI Desktop, enter the database credentials and click **Refresh**. See [powerbi/README.md](powerbi/README.md).

## Repository structure

```
data/        raw files (git-ignored), reference corridor mapping
sql/         00_setup → 01_raw → 02_staging → 03_mart → 04_analysis → 05_reporting, plus tests
scripts/     run_sql.py, load_raw.py / load_csv.py, merits_to_csv.py
powerbi/     PBIP project (TMDL model + PBIR report) and the Power BI guide
docs/        data model, data profile, findings, dashboard images and PDF
notebooks/   exploratory analysis
```
