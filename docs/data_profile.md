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
- Company codes, identified by matching train numbers against the GTFS:

| Code | Trains in ES | MAD–BCN trains | Match | Likely operator |
|---|---|---|---|---|
| 1171 | 2,227 | 86 | 96 % Renfe GTFS | **Renfe** (AVE/LD) |
| 3780 | 61 | 21 | 100 % Ouigo GTFS | **Ouigo** |
| 3860 | 79 | 33 | none | **Iryo** (to confirm) |
| 5220 / 5187 | 14,271 / 1,144 | 0 | ~5 % Renfe | Renfe regional/commuter (to confirm) |
| 1187 | 86 | 0 | none | SNCF (France–Spain) (to confirm) |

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

`data/reference/corridor_mapping.csv` holds the proposal, marked `status = provisional`. It has one row per directed Kaggle route (62), plus the CNMC corridors that have no Kaggle route.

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
