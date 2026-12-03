# Data profile

Summary of the EDA in [`notebooks/01_eda.ipynb`](../notebooks/01_eda.ipynb): one profile per raw source, the quality problems found, and the proposed cleaning decisions for the staging layer.

All files were read in memory from `data/raw/` and nothing there was modified. The two large CSVs were profiled in a single full streaming pass, so counts, nulls, duplicates, category frequencies, min/max and lead-time histograms are **exact**. Percentiles come from a random sample: 1 % of rows, capped at 500k.

| Source | Rows | Time range | Verdict |
|---|---|---|---|
| A — Kaggle Renfe prices | **38,753,060** | scraped 2019-04-11 → 2020-10-07; departures to 2020-12-05 | Main price source. Needs deduplication and name normalisation |
| A′ — Zenodo Renfe prices | 7,671,354 | scraped 2019-04-11 → 2019-08-22 | **Strict subset of Kaggle**: drop it |
| B — CNMC (4 files) | 722 / 342 / 344 / 1,001 | 2016T1 → 2026T2 (prices from 2022T4) | Clean. Revenue is **not** published by operator |
| C — Renfe AVLD GTFS | 7,362 trips | 2026-12-03 → 2027-01-19 (calendar stub to 2027-09) | Usable for Q8 |
| C — Ouigo GTFS (2 versions) | 45 / 69 trips | 2025-05 → 2025-09 and 2026-06 → 2026-12 | Usable for Q8 |
| C — "Ouigo" 2026-08 zip | — | 2026-08-10 → 2026-12-12 | **Not GTFS**: pan-European MERITS dump, which includes Iryo |

---

## A — Kaggle: Spanish High Speed Rail tickets pricing

`kaggle_renfe/archive.zip` holds a single file, `thegurus-opendata-renfe-trips.csv` (7.8 GB uncompressed). The plan expected about 2.6M rows; the file has 38.75M.

| Column | Type | % null | Example | Notes |
|---|---|---|---|---|
| `id` | int | 0 | 52 | 1…38,753,060, strictly increasing, unique |
| `company` | text | 0 | renfe | Always `renfe` |
| `origin` | text | 0 | MADRID | 30 values, including accent variants |
| `destination` | text | 0 | BARCELONA | Same |
| `departure` | timestamp | 0 | 2019-05-18 10:30:00 | |
| `arrival` | timestamp | 0 | 2019-05-18 13:15:00 | Some values have seconds (e.g. `23:40:12`) |
| `duration` | float (h) | 0 | 2.75 | Equals `arrival − departure` (100 % within 0.05 h) |
| `vehicle_type` | text | 0 | AVE | 30 values |
| `vehicle_class` | text | **20.73** | Turista | Null mostly in Mar–Apr 2020 (see below) |
| `price` | float (€) | **23.64** | 75.40 | Range 0 – 342.80; median 55.70 |
| `fare` | text | **20.73** | Promo | Null exactly when `vehicle_class` is null |
| `seats` | float | **96.78** | 221 | Only filled for scrapes in Sep–Oct 2020 |
| `meta` | JSON text | 0 (`{}` in 61 %) | `{"Turista": {"Promo": 34.0, …}}` | From 2020-01: prices (and later seats) of every class/fare on the train |
| `insert_date` | timestamp | 0 | 2019-04-11 21:49:48 | Scrape time. 12,174 values have microseconds |

**Key values (full file)**
- **Routes:** 62 directed routes over 30 city names. All but four pairs touch Madrid; the exceptions are Barcelona–Zaragoza and Barcelona–Valencia, in both directions.
  - Top routes: MAD→BCN 4.34M, BCN→MAD 4.16M, MAD→SVQ 3.56M, SVQ→MAD 3.54M, MAD→VLC 3.38M, VLC→MAD 3.22M rows.
- **`vehicle_type`:** AVE 66.3 %, ALVIA 8.4 %, INTERCITY 2.9 %, REGIONAL 2.8 %, AVANT 2.7 %, AV City 2.5 %, MD 2.4 %. There are also mixed types (`AVE-LD`, `MD-AVE`…) plus AVLO, EUROMED and ALTARIA.
- **`vehicle_class`:** Turista 61.6 %, Turista con enlace 7.2 %, Preferente 5.8 %, Turista Plus 4.3 %, and rare oddities: `TuristaSólo plaza H`, `Turista Plus - Turista`, `Cama …`.
- **`fare`:** Promo 42.3 %, Flexible 22.6 %, Adulto ida 6.9 %, Promo + 6.6 %, YOVOY 0.7 %, Básica 0.2 %, and a long tail (`Mesa`, `4x100`, `Grupos Ida`…).

**Booking lead time** (`departure − insert_date`) — this column **exists**, so Q1 is feasible:

| < 0 d | 0 d | 1–3 d | 4–7 d | 8–14 d | 15–30 d | 31–60 d | 61–90 d |
|---|---|---|---|---|---|---|---|
| 0.07 % | 1.4 % | 4.7 % | 6.3 % | 11.6 % | 27.2 % | 40.0 % | 8.8 % |

Median 30 days, p99 85 days. In 2019 the scraper looked at most about 60 days ahead; in 2020, up to about 90.

**Coverage changes over time** (by scrape month, sample):

| Period | Routes | Class/fare null | Price null | `meta` filled | `seats` filled |
|---|---|---|---|---|---|
| 2019-04 → 2019-08 | 8 | < 1 % | 4–13 % | 0 % | 0 % |
| 2019-10 → 2020-01 | 10 | 1–3 % | 4–6 % | 0 → 97 % | 0 % |
| 2020-02 | 50 | 3 % | 3 % | 97 % | 0 % |
| **2020-03 / 2020-04** | 32 | **50 % / 96 %** | **50 % / 96 %** | 50 % / 4 % | 0 % |
| 2020-06 → 2020-07 | 32 | 3 % | 3 % | 97 % | 0 % |
| 2020-09 → 2020-10 | 20 | 8 % | 8 % | 92 % | 92 % |

About half of all rows (≈ 18.7M) come from Feb–Apr 2020. Most of the null class/fare/price is the **COVID lockdown**: trains were still listed but nothing was on sale.

**Quality problems**
1. **20.4 % exact duplicates** (7.9M rows) on the business key (scrape time, origin, destination, departure, arrival, type, price, class, fare). Most come from the 2019 period, which appears roughly twice; see the Zenodo overlap.
2. **City name variants:** `CÓRDOBA`/`CORDOBA`, `LEÓN`/`LEON`, `MÁLAGA`/`MALAGA`, `CASTELLO`/`CASTELLON`.
3. **Type name variants:** `INTERCITY` vs `Intercity`. Mixed types (`AVE-LD`, `LD-AVE`, `MD-AVE`…) are connections, i.e. two trains on one ticket.
4. **Concatenated class labels:** `TuristaSólo plaza H` (wheelchair-space only); `Turista - Turista Plus` (different class on each leg).
5. **Rows with no offer:** null class + fare + price (8.0M rows), almost all in Mar–Apr 2020.
6. **Null price with known class/fare:** that class/fare was not on sale (sold out or not offered). This is information, not an error.
7. **`price = 0`:** a handful of rows (min 0.00). Max is 342.80.
8. **Changing scraper scope:** routes, `meta` and `seats` appear and disappear over time, so a 2019 vs 2020 comparison must be restricted to common routes and classes.
9. **Timestamp formats:** `insert_date` sometimes has microseconds, and `arrival` sometimes has seconds.

**Proposed cleaning (staging)**
- Deduplicate on the 9-column business key (keep the lowest `id`).
- Normalise names: upper case, no accents, `CASTELLO → CASTELLON`, `Intercity → INTERCITY`. Map cities to `corridor_key` via `corridor_mapping.csv`.
- Keep null-price rows, flagged `is_available = false`. Q1–Q4 use only available prices; the null share is itself a demand signal (sold out).
- Add `is_offer_row = false` for rows with null class/fare (no offer at all) and exclude them from pricing.
- Flag `price <= 0` as invalid and exclude it.
- Split class labels into `class` + `restriction` (`Sólo plaza H`) and mixed types into `is_connection`.
- Derive `days_ahead = departure − insert_date` in days; drop the 0.07 % with negative values.
- Add `scrape_period` (`2019`, `2020-pre-covid`, `2020-lockdown`, `2020-post-lockdown`). The **2019 period on the 8 core routes** is the clean "pre-competition" baseline for Q1–Q4.
- Leave `meta` and `seats` in raw. They are only worth parsing if we need all fares per train (`meta`) or occupancy for Sep–Oct 2020 (`seats`).

---

## A′ — Zenodo: Renfe 2019 (`zenodo_renfe/renfe.csv`)

| Column | Type | % null | Example |
|---|---|---|---|
| `insert_date` | timestamp | 0 | 2019-04-11 21:50:04 |
| `origin` / `destination` | text | 0 | MADRID / BARCELONA |
| `start_date` / `end_date` | timestamp | 0 | 2019-05-22 14:30:00 |
| `train_type` | text | 0 | AVE (16 values) |
| `price` | float | 7.47 | 66.75 (0 – 342.80, median 58.15) |
| `train_class` / `fare` | text | 0.35 | Turista / Promo |

- **7,671,354 rows**, 0.15 % duplicates, scraped 2019-04-11 → 2019-08-22.
- It does have the scrape time, so lead time is computable (median about 25 days, max about 60).
- It is **not** Madrid–Barcelona only. It covers the same 8 routes as Kaggle 2019: Madrid ↔ Barcelona, Sevilla, Valencia and Ponferrada.
- **Overlap: 100 % of distinct Zenodo rows are in Kaggle**, with the same 9 business columns. Zenodo is essentially a deduplicated extract of Kaggle's 2019 period. In that window Kaggle has each row about twice, which explains most of Kaggle's 20 % duplicates.
- **Decision: do not load Zenodo.** Deduplicating Kaggle gives the same data plus 2020.

---

## B — CNMC (`cnmc/*.csv`, `;` separator, `,` decimal, UTF-8 BOM)

| File | Rows | Grain | Metrics | Range |
|---|---|---|---|---|
| `ds_24406_1` | 722 | quarter × product × corridor × company × service type | revenue €, seats, seat-km, train-km, passengers, passenger-km | 2016T1–2026T2 |
| `ds_24408_1` | 342 | quarter × corridor × company | seats (M), passengers (M) | 2016T1–2026T2 |
| `ds_24409_1` | 344 | quarter × company × route | average price € | 2022T4–2026T2 |
| `ds_24410_1` | 1,001 | month × company × route | average price € | 2022-11–2026-06 |

No duplicates and no nulls in key columns.

**Key values**
- **Products:** `LD AV` (by corridor and operator), plus `Cercanías`, `LD Convencional`, `MD AV` and `MD Convencional` (national totals only).
- **Corridors (`Corredor`):** Madrid-Barcelona, Madrid-Sevilla, Madrid-Valencia, Madrid-Alicante, Madrid-Málaga/Granada, Resto, Total.
- **Price routes (`Trayecto`):** the same city pairs, except **`Madrid-Málaga`** instead of `Madrid-Málaga/Granada`. There is no Resto and no Total.
- **Companies:** volume files use `Renfe Viajeros`, `OUIGO`, `Iryo` and `Total`. Price files split Renfe into **`Renfe-AVE`** and **`Renfe-AVLO`**, and also have `Total`.
- **Operator entry dates (first quarter with data):**
  - Madrid-Barcelona: Ouigo 2021T2, Iryo 2022T4.
  - Madrid-Valencia: Ouigo and Iryo 2022T4.
  - Madrid-Sevilla and Madrid-Málaga/Granada: Iryo 2023T1, Ouigo 2025T1.
  - Madrid-Alicante: both 2023T2.

**Quality problems / gotchas**
1. **Revenue is never published per operator.** In `ds_24406`, `Ingresos` is filled only on `Empresa = Total` rows (LD AV per corridor, and the other products), and only from 2018T1. Every operator row has null revenue. That is why 53 % of revenue values are null overall; no quarter is "missing" as such.
2. **Seats start in 2018T1.** Passengers, passenger-km and train-km start in 2016T1.
3. `Total` rows of LD AV have revenue but **no** passengers or seats. Corridor totals therefore have to be rebuilt by summing the operators.
4. **The two volume files agree:** `ds_24408` (millions, 4 decimals) equals `ds_24406` / 10⁶, with a maximum difference of 0.0001 M on all 342 rows. `ds_24408` is redundant.
5. The `Málaga/Granada` corridor appears as `Madrid-Málaga` in the price files.
6. Renfe is one company in the volume files but two brands (AVE, AVLO) in the price files.

**Proposed cleaning**
- Load `ds_24406` (LD AV, operator rows) as the source of passengers, seats and passenger-km. Use `ds_24408` only as a test.
- Load corridor-level revenue (`Empresa = Total`) into a separate grain: corridor × quarter.
- Load `ds_24409` and `ds_24410` as an operator × route price fact. Map `Renfe-AVE` and `Renfe-AVLO` to operator Renfe with a `brand` attribute.
- Normalise `Trimestre` (`2025T3`) to `year`, `quarter` and a `quarter_start_date`.
- **Q7 must change.** Revenue per passenger-km by operator is not possible. Options:
  - (a) corridor-level revenue ÷ passenger-km, indexed to 2019 = 100;
  - (b) CNMC average price by operator from 2022T4, compared against the Kaggle 2019 average price for the same route.

---

## C — Timetables

### Renfe AVLD GTFS (`20261203_010008_RENFE_AVLD.zip`)
- 682 routes, 7,362 trips, 1,006 stops, 63,288 stop_times. Every trip has its own `service_id`, with one calendar row per trip.
- **Real coverage: 2026-12-03 → 2027-01-19.** `calendar_dates` stretches the range to 2027-09-29, but no trips run after mid-January.
- `route_short_name` is the product: Regional, Intercity, AVE, AVANT, AVLO, AVE Euromed, AVANT EXP, CHARTER. `route_long_name` and `trip_headsign` are 100 % empty.
- **Header and values are padded with spaces**, so they must be trimmed on load.
- `stop_id` is the 5-digit Adif/UIC station code (`60000` = Madrid Puerta de Atocha).
- **Madrid–Barcelona:** stops are Atocha `60000` and Chamartín `17000` ↔ Sants `71801`. A typical Tuesday (**2026-12-15**) has **58 trains** (28 MAD→BCN, 30 BCN→MAD), **all AVE**. No AVLO train runs Madrid–Barcelona in this feed.

### Ouigo GTFS (`20250521_…`, `20260702_…`)
- Agency `OUIGO Espana`. Stop ids are 9-digit UIC codes (`007160000`), the same stations as Renfe with a `0071` prefix. `stop_timezone` is wrongly set to `Europe/Amsterdam`.

| Version | Routes | Trips | Stops | Calendar | MAD–BCN on a typical Tuesday |
|---|---|---|---|---|---|
| 2025-05-21 | 8 | 45 | 16 | 2025-05-15 → 2025-09-14 | 10 (5 + 5) |
| 2026-07-02 | 11 | 69 | 16 | 2026-06-26 → 2026-12-12 | 10 (5 + 5) |

- Same 16 stations in both versions. Only 20 train numbers are shared between them.
- The 2026 version adds Barcelona–Sevilla, Córdoba–Barcelona and Valladolid–Murcia/Alicante/Valencia.
- Madrid–Barcelona frequency is unchanged at 10 trains per day.

### "Ouigo" `20260820_020221_Ouigo.zip` — MERITS, not GTFS
- Contents: UIC MERITS EDIFACT files (`TSDUPD` stations, `SKDUPD` timetables, 11 parts, about 650 MB), plus `report.html`. Validity is 2026-08-10 → 2026-12-12.
- It is a **pan-European** timetable: 55,128 stations, 986 of them in Spain. 17,872 trains call in Spain.
- Company codes, matched against the GTFS train numbers and **confirmed in the ERA Organisation Codes register** (see Decisions, 9b):

| Code | Trains in ES | MAD–BCN trains | Match with GTFS | Registered company |
|---|---|---|---|---|
| 1171 | 2,227 | 86 | 96 % Renfe GTFS | **Renfe Viajeros S.M.E., S.A.** |
| 3780 | 61 | 21 | 100 % Ouigo GTFS | **OUIGO España S.A.U.** |
| 3860 | 79 | 33 | none | **Intermodalidad de Levante S.A. (ILSA / Iryo)** |
| 5220 | 14,271 | 0 | ~5 % (coincidence) | Ferrocarrils de la Generalitat de Catalunya (FGC) |
| 5187 | 1,144 | 0 | ~5 % (coincidence) | Euskotren |
| 1187 | 86 | 0 | none | SNCF Voyageurs (France) |
| 1094 | 4 | 0 | none | CP – Comboios de Portugal |

- **MAD–BCN on a Tuesday in Sep–Oct 2026: 99–103 trains in total** = Renfe 62–65 + Iryo 26–28 + Ouigo 10.
  - Renfe trains drop out after 2026-11-03, when their part of the file ends.
- **This is the only Iryo timetable we have.** It is the best single source for Q8: all three operators, on the same dates, in one format.

**Proposed cleaning**
- Load the GTFS `stops`, `trips`, `stop_times`, `calendar` and `calendar_dates` for Renfe and the latest Ouigo, trimming all fields.
- Normalise every station to the 9-digit UIC code (`'0071' || lpad(stop_id, 5, '0')` for Renfe).
- Parse MERITS in Python (`scripts/`) into a flat CSV with these columns, then load it into raw: `company_code`, `train_number`, `valid_from`, `valid_to`, `days_bitmap`, `stop_seq`, `uic`, `arr`, `dep`.
- Q8 should use one common reference week with all three operators: **a Tuesday in mid-Oct 2026 from MERITS**. The GTFS feeds are then a cross-check.

---

## Corridor mapping

`data/reference/corridor_mapping.csv` holds the mapping, now marked `status = confirmed` (see Decisions, 4–5). It has one row per directed Kaggle route (62), plus the CNMC corridors that have no Kaggle route.

The header was extended from the skeleton:

```
corridor_key,direction,kaggle_route,cnmc_corridor,cnmc_trayecto,gtfs_origin_stop,gtfs_dest_stop,status
MAD-BCN,MAD>BCN,MADRID-BARCELONA,Madrid-Barcelona,Madrid-Barcelona,007160000|007117000,007171801,provisional
```

- **`corridor_key`** is an undirected city pair (`MAD-BCN`); `direction` keeps the direction.
- **`cnmc_corridor`** links to the volume files and **`cnmc_trayecto`** to the price files. `cnmc_trayecto` is filled only for the end-point pairs (Barcelona, Sevilla, Valencia, Alicante, Málaga).
- **`gtfs_*_stop`** holds 9-digit UIC codes separated by `|`. Madrid = Atocha | Chamartín. Every code was checked against the Renfe and Ouigo GTFS.
- **Assignment of intermediate cities** (an assumption: it follows the HSR line each city sits on):

| CNMC corridor | Cities |
|---|---|
| Madrid-Barcelona | Zaragoza, Lleida, Tarragona, Girona, Guadalajara, Huesca |
| Madrid-Sevilla | Córdoba, Ciudad Real, Cádiz |
| Madrid-Málaga/Granada | Málaga, Granada |
| Madrid-Valencia | Cuenca, Castellón |
| Madrid-Alicante | Albacete |
| Resto | Valladolid, Segovia, León, Palencia, Zamora, Ponferrada, Toledo |
| Resto (no Madrid) | Barcelona–Zaragoza, Barcelona–Valencia |

---

## Open questions

1. **CNMC corridor definition.** Does `Madrid-Barcelona` include Madrid–Zaragoza or Madrid–Lleida trips, or only end-to-end travel? The assignment of intermediate cities above is an assumption. Check the CNMC methodological note.
2. **MERITS company codes:** confirm 3860 = Iryo, 5220 / 5187 = Renfe regional/commuter, and 1187 = SNCF (UIC RICS code list).
3. **2019 duplication in Kaggle:** is each 2019 scrape really stored twice (e.g. the original and a re-upload)? After deduplication, do the 2019 counts match Zenodo exactly?
4. **Tarragona in Kaggle:** is it `Camp de Tarragona` (AV) or `Tarragona` (conventional)? It probably depends on `vehicle_type`. Both codes are in the mapping for now.
5. **Lead-time asymmetry:** 2019 scrapes look at most ~60 days ahead and 2020 scrapes ~90 days. Should the Q1 booking curve be capped at 60 days for comparability?
6. **Fare names across years:** `Básica` and `YOVOY` appear only in 2020. Are they renamed or new fares? A mapping to a common fare family is needed for Q2.
7. **Q7 redesign:** CNMC has no revenue per operator. Choose between corridor-level revenue per passenger-km and CNMC average price per operator against the Kaggle 2019 average.
8. **No Iryo GTFS** in the National Access Point (NAP) download. Is a separate Iryo feed available, or is MERITS the only source?
9. **Renfe GTFS AVLO:** the feed has 24 AVLO routes but none on Madrid–Barcelona in Dec 2026–Jan 2027. Was AVLO withdrawn from this corridor? Check against the CNMC `Renfe-AVLO` price series, which shows whether prices continue to 2026.
10. **`meta` JSON (2020):** worth parsing? It gives every class/fare price per train in a single row, which is cleaner for Q2 than separate rows.

---

## Decisions (2026-12-03, after the EDA)

These decisions are implemented in `sql/02_staging`. Every step logs its counts in `staging.etl_log`.

| # | Decision | Status / evidence |
|---|---|---|
| 1 | **Zenodo is dropped.** | 100 % of its distinct rows are in Kaggle (see 2). |
| 2 | **Price baseline = Kaggle, Apr–Dec 2019, after removing exact duplicates** (all columns except `id`, keeping the lowest `id`). **2020 is excluded** (COVID, changing scraper scope). | Done. See the results table below. |
| 3 | **Booking curve (Q1) capped at 60 days** ahead. | No filter needed: in the 2019 baseline the maximum is 59.8 days. |
| 4 | **CNMC corridors** include trips between any pair of municipalities in the corridor (CNMC passengers methodology note), so mapping intermediate cities to their corridor is correct. **Route-level prices (Q7) are compared only on the 5 end-to-end routes**: Madrid–Barcelona, –Valencia, –Sevilla, –Málaga, –Alicante (`is_endpoint_route`). | Mapping set to `confirmed` (62 / 62 rows). |
| 5 | **Tarragona:** `vehicle_type` starting with AVE or AV → Camp de Tarragona (`007104104`); anything else → Tarragona (`007171500`). | In `stg_ticket_prices`. No Tarragona route exists in the 2019 baseline, so it has no effect yet. |
| 6 | **Competition scope = the 5 LD AV corridors** (`is_ld_av_corridor`). Toledo, Segovia, Valladolid and Ciudad Real (mostly Avant) appear only in Q1–Q4. | The 2019 baseline has 10 routes: MAD↔BCN, SVQ and VLC (endpoints), plus MAD↔PON and MAD↔GRX (Granada, Oct–Dec only). |
| 7 | **Q7.** Main measure: CNMC average price by operator (`ds_24409` / `ds_24410`) against Renfe Kaggle 2019, on the end-to-end routes, same months (Apr–Dec). The CNMC criteria are replicated on Kaggle (definition below). Complement: corridor revenue per passenger-km since 2018 (revenue starts in 2018T1), indexed to 2019 = 100. | Definition below. **Kaggle 2019 covers only 3 of the 5 routes**: Málaga and Alicante appear only in 2020. |
| 8 | **AVLO on Madrid–Barcelona:** the `Renfe-AVLO` series in `ds_24410` stops after **October 2025** (last value 49.07 €). In `ds_24409` the last quarter is 2025T4. On the other four routes it continues to 2026-06. | Finding for the story (logged as `avlo_mad_bcn_last_month_yyyymm = 202510`). |
| 9 | **MERITS.** a) licence, b) company codes, c) extractor, d) validation. | See below. |
| 10 | Corridor mapping status → `confirmed`. | Done. |

### Answers to the open questions

| # | Answer |
|---|---|
| 1 | Yes. A corridor includes every OD pair inside it, so the mapping of intermediate cities stands. Route prices are compared end to end only (decision 4). |
| 2 | Confirmed in the ERA Organisation Codes register (teleref.era.europa.eu, downloaded 2026-12-03): **1171 = Renfe Viajeros**, **3860 = ILSA (Iryo)**, **3780 = OUIGO España**, 5220 = FGC, 5187 = Euskotren, 1187 = SNCF Voyageurs, 1094 = CP. Two earlier guesses were wrong: 5220 and 5187 are FGC and Euskotren, **not Renfe regional**. |
| 3 | **Yes: Kaggle 2019 is Zenodo uploaded twice.** In the Zenodo window (scrapes up to 2019-08-22 19:06:26, 8 routes), Kaggle has 15,342,708 rows = exactly 2 × 7,671,354 (Zenodo's row count). It has 7,659,524 distinct rows = exactly Zenodo's distinct count. |
| 4 | Decided by `vehicle_type` (decision 5). |
| 5 | Yes, capped at 60 days. With 2020 excluded, the asymmetry disappears anyway. |
| 6 | Closed, no action: `Básica` and `YOVOY` exist only in 2020, which is excluded. Fare families use the 2019 fares only: Promo (Promo, Promo +), Flexible (Flexible, Individual-Flexible, Doble Familiar-Flexible), Adulto ida, Other. |
| 7 | Decided (decision 7). |
| 8 | MERITS is the only source of Iryo timetables. Anything missing is declared as a limitation. |
| 9 | Yes, confirmed by the CNMC price series (decision 8). |
| 10 | Closed, no action: `meta` is only filled in 2020, which is excluded. |

### Kaggle 2019 baseline: results (`staging.stg_ticket_prices`)

| Step | Rows |
|---|---|
| `raw.kaggle_trips` (full file) | 38,753,060 |
| Scraped in 2019 and departing Apr–Dec 2019 | 15,767,787 |
| After removing exact duplicates | 8,084,603 (7,683,184 removed, 48.7 %) |
| − observations after departure (negative lead time) | 13,737 |
| − price = 0 | 50 |
| **`staging.stg_ticket_prices`** | **8,070,816** |

- **Scrapes:** 2019-04-11 → 2019-11-12, covering 10 routes. Every route is mapped.
- **Availability:** a price is available on 92.7 % of rows; 0.4 % are "no offer" rows (class and fare null).
- **Scrape coverage is uneven over the year.** On the end-to-end routes, scrapes per departure month:

  | Months | Scrape days per month |
  |---|---|
  | May–Jun | 50–63 |
  | Apr, Jul | ~19–35 |
  | Aug–Sep | 15–18 |
  | Nov–Dec | 8–9 |
  | Oct | 2 |

### Q7: replicating the CNMC price definition on Kaggle 2019

**CNMC methodology** (*Metodología para la determinación de los precios medios trimestrales en el transporte ferroviario de viajeros*, data.cnmc.es, 2025-10):
- Since October 2022, CNMC captures daily, from each operator's website, the price of the **basic ticket ("billete básico")**.
- Prices are taken for travel **from the next day up to 40 days ahead**, on the 5 point-to-point routes, in both directions.
- Excluded: intermediaries, promo-code discounts and paid extras.

The averaging works in steps:
1. For each purchase day c, travel day v and company/ticket type e, average over the departures h with a price: P(c,v,e) = mean_h P(h,c,v,e).
2. Per travel day: P(v,e) = (1/40) Σ_{i=1..40} P(v−i, v, e).
3. Monthly and quarterly values are the mean of P(v,e) over the days of the period. "Total" is the same calculation without separating companies.

**Replication on Kaggle 2019** (to be implemented in `sql/04_analysis/q7_revenue_index.sql`):

| CNMC element | Kaggle 2019 equivalent |
|---|---|
| Company / brand | Renfe; direct AVE trains (`train_type IN ('AVE', 'AVE-TGV')`, no connections). This is the precursor of `Renfe-AVE`. AVLO did not exist in 2019. |
| Basic ticket | `seat_class = 'Turista'`, `fare = 'Promo'` (Renfe's base fare in 2019, before the 2020 rename to "Básico"), `is_available` |
| Lead time | `days_ahead_calendar` between 1 and 40 (travel date − purchase date) |
| P(c,v,e) | Several scrapes per day per train → average per train and purchase day first, then over trains |
| P(v,e) | Mean over the purchase days **available** (CNMC divides by 40; Kaggle does not have every day) |
| Period | Monthly mean over travel days; **April–September only** in both sources (Kaggle scrape coverage is thin from October on). Period value = mean of the monthly means (each month weighs the same) |
| Routes | MAD↔BCN, MAD↔SVQ, MAD↔VLC, both directions, with a 2019 base. Málaga and Alicante: CNMC 2022+ evolution only, no 2019 index (shown with a note) |

Main known biases:
- VAT: both series **include VAT**. The CNMC quarterly report states that its prices are collected from the operators' websites "IVA incluido", and Kaggle prices are what renfe.com showed. No adjustment.
- "Promo" in 2019 is not exactly the same product as "Básico" in 2022+.

### Decisions after the P7 definition (2026-12-03)

| # | Topic | Decision |
|---|---|---|
| P7-a | Routes | MAD–BCN, MAD–SVQ, MAD–VLC with 2019 = 100. Málaga and Alicante only as CNMC 2022+ evolution, no index, with a note. |
| P7-b | Months | Compare April–September only, in both sources. Monthly mean first, then mean of the months (equal weight). |
| P7-c | VAT | Both series include VAT ("IVA incluido" in the CNMC report). No adjustment. |
| P8 | Weights | Trains weighted by seats (estimated seats per train, see `fact_service`). |
| Rev | Revenue per passenger-km | Index from 2018 on, 2019 = 100. |

### MERITS (decision 9)

**a) Licence.**
- The MERITS zip (`20260820_020221_Ouigo.zip`) contains no licence file.
- `licences_and_sources.txt` exists only in the two Ouigo GTFS zips. It is a generic MERITS notice about third-party feeds converted into MERITS: Euskotren under CC BY 4.0, plus FGC, Elron, Vivi, EAV, and Stena Line (custom licence: attribution, redistribution under the same terms). **It says nothing about Renfe, Iryo or Ouigo data.**
- So the applicable terms are those of the NAP download (nap.transportes.gob.es).
- Consequence: raw files stay out of git (as they already are). Only derived aggregates are published, with the source cited.
- This also shows that the "Ouigo GTFS" feeds were generated from MERITS.

**b) Company codes:** confirmed in the ERA register (open question 2 above).

**c) Extractor:** `scripts/merits_to_csv.py` → `data/processed/merits_services.csv` (git-ignored).
- 1,091,603 MERITS train records were read; **417 services** were kept on the 5 end-to-end routes.
- Columns: operator, origin, destination, departure time and running days (validity + day bitmap), plus the train number as an identifier.
- `staging.stg_merits_services` expands it to 26,544 train-days, 2026-08-13 → 2026-12-12.

**d) Validation against CNMC seats.**
- Inputs:
  - trains on a typical Tuesday (**2026-10-13**) from MERITS;
  - CNMC seats offered by operator in the latest comparable quarters (2025T4, same quarter one year earlier, and 2026T2, the latest published). MERITS covers 2026T3–T4, which CNMC has not published yet.

| Corridor | Trains on the Tuesday (Renfe / Iryo / Ouigo) | Train share | CNMC seat share 2025T4 | CNMC seat share 2026T2 |
|---|---|---|---|---|
| MAD-BCN | 65 / 28 / 10 | 63 / 27 / 10 % | 53 / 28 / 18 % | 54 / 30 / 16 % |
| MAD-SVQ | 36 / 14 / 6 | 64 / 25 / 11 % | 57 / 24 / 19 % | 62 / 22 / 15 % |
| MAD-VLC | 33 / 12 / 8 | 62 / 23 / 15 % | 53 / 27 / 20 % | 53 / 29 / 18 % |
| MAD-AGP | 23 / 8 / 5 | 64 / 22 / 14 % | 64 / 21 / 15 % | 69 / 18 / 14 % |
| MAD-ALC | 31 / 0 / 6 | 84 / 0 / 16 % | 67 / 3 / 30 % | 74 / 3 / 24 % |

- **Coherent.** Renfe and Iryo shares match within about ±10 points.
- Ouigo's seat share is consistently about twice its train share, as expected from its double-deck trains. Implied seats per train-day: Ouigo ~550–740 against ~300–500 for Renfe and Iryo.
- Two consequences for Q8:
  - **frequency is not capacity**, so Q8 should weight trains by seats per train where shares are compared;
  - Iryo runs no Madrid–Alicante train on that Tuesday, though CNMC reports 3 % of seats (≈ 0.03 M per quarter), so Iryo likely runs it on some days only.
- On the same Tuesday the Renfe GTFS has 58 Madrid–Barcelona trains (2026-12-15) against 65 in MERITS (2026-10-13). The difference is seasonal or due to different dates; both are Renfe AVE.

### Staging tables

| Table | Rows | Grain |
|---|---|---|
| `staging.stg_corridor_mapping` | 62 | directed Kaggle route |
| `staging.stg_ticket_prices` | 8,070,816 | price observation (train × class × fare × scrape), 2019 |
| `staging.stg_cnmc_operator_quarter` | 342 | corridor × operator × quarter (passengers, pkm, seats, seat-km, train-km) |
| `staging.stg_cnmc_corridor_revenue_quarter` | 204 | corridor × quarter (revenue, from 2018T1) |
| `staging.stg_cnmc_price_quarter` | 344 | route × brand × quarter |
| `staging.stg_cnmc_price_month` | 1,001 | route × brand × month |
| `staging.stg_gtfs_services` | 7,736 | Renfe train × OD × date (Dec 2026 – Jan 2027) |
| `staging.stg_merits_services` | 26,544 | train × OD × date, 3 operators (Aug – Dec 2026) |

CNMC consistency check: `ds_24408` matches `ds_24406` exactly. The maximum difference is 0.00006 M passengers (rounding), and every row matches.
