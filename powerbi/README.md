# Power BI

The report reads the `mart` schema of the local PostgreSQL database. Complex metrics (medians, booking-curve buckets, 2019 price indices, time-band supply) are calculated in SQL and served by the `rpt_*` views. Additive ratios (market share, load factor, year-on-year growth) are also written as DAX measures on `fact_corridor_quarter`, and must match the SQL values: a cross-check between the two layers.

## Build order (before refreshing Power BI)

```bash
python scripts/run_sql.py sql/03_mart        # star schema
python scripts/run_sql.py sql/04_analysis    # q1-q8 analysis views (used by the tests)
python scripts/run_sql.py sql/05_reporting   # rpt_* views for Power BI
python scripts/run_sql.py sql/tests          # data quality + reporting checks
```

Rebuilding `sql/03_mart` drops the facts with `CASCADE`, which also drops the `rpt_*` and `mv_*` views. Always re-run `sql/05_reporting` afterwards. If only the data changed (same tables), refreshing is enough:

```sql
REFRESH MATERIALIZED VIEW mart.mv_booking_curve;
REFRESH MATERIALIZED VIEW mart.mv_price_vs_2019;
```

**Connector limitation.** The Power BI PostgreSQL connector does not list materialized views in the Navigator. The two slow views are therefore materialized as `mv_*`, and each has a plain view `rpt_*` (`SELECT *`) on top that Power BI can see. Import the `rpt_*` names only. A test (`rpt_are_plain_views`) fails if an `rpt_*` is materialized.

## Connecting Power BI Desktop to PostgreSQL

1. **Get data → PostgreSQL database**.
2. Server: `localhost:5432` · Database: `rail`.
3. Data connectivity mode: **Import**.
4. Credentials: choose **Database** and use `PG_USER` / `PG_PASSWORD` from `.env` (never commit them).
5. In the Navigator, select only the tables and views listed below, all in schema `mart`.
6. Mark `dim_date` as the date table (column `date`).

> On a clean machine you may need the Npgsql provider. Recent Power BI versions include it. If the server's certificate is not trusted, untick "Encrypt connections" for localhost.

## What to import

### Reporting views (one per report page)

| View | Grain | Key columns | Type |
|---|---|---|---|
| `rpt_booking_curve` | corridor × days-ahead bucket (Renfe 2019, direct AVE) | `median_promo_price_eur`, `median_cheapest_offer_eur`, `pct_trains_without_promo`, `promo_price_observations`, `train_day_observations`, `bucket_sort` | view on materialized `mv_booking_curve` (17 s unmaterialized) |
| `rpt_price_vs_2019` | route × operator brand × year (Apr–Sep) | `avg_price_eur`, `renfe_2019_base_eur`, `price_index_2019_100`, `months_covered`, `operator_group`, `market_avg_price_eur`, `market_index_2019_100` | view on materialized `mv_price_vs_2019` (15 s unmaterialized) |
| `rpt_supply_by_hour` | corridor × operator × time band (MERITS 2026) | `trains_per_day`, `seats_per_day`, `pct_of_band_seats`, `time_band_sort`, `operator_group` | view |
| `rpt_market_quarter` | corridor × operator × quarter (CNMC) | `passengers`, `seats_offered`, `load_factor_pct`, `market_share_pct`, `entrants_present`, `period`, `operator_is_active_entrant`, `operator_group` | view |

Sort the text columns by their `_sort` column (`days_ahead_bucket` by `bucket_sort`, `time_band` by `time_band_sort`).

`operator_group` shows Iryo on MAD–ALC as `OTHERS` (4 % of passengers). Use it as the legend on per-operator visuals.

The CNMC market average in `rpt_price_vs_2019` is a column (`market_avg_price_eur`, `market_index_2019_100`), repeated on every operator row of the same route and year, not an operator row. Show it as a line or a card with `MAX`, never summed.

### Dimensions

`dim_date`, `dim_corridor`, `dim_operator`, plus `dim_train_type`, `dim_class` and `dim_fare` if the page needs Kaggle detail.

### Facts (optional, for drill-down)

| Table | Note |
|---|---|
| `fact_corridor_quarter`, `fact_corridor_revenue_quarter`, `fact_price_month`, `fact_price_month_market`, `fact_service` | small, safe to import |
| `fact_ticket_price` | 7.5 M rows: import only if a page needs ticket-level detail |
| `bridge_operator_corridor_entry` | entry and exit dates, for annotations |

## Relationships

All relationships are many-to-one (*:1) with a single filter direction, from dimension to fact or view.

| From (many) | Column | To (one) | Column |
|---|---|---|---|
| `rpt_booking_curve` | `corridor_sk` | `dim_corridor` | `corridor_sk` |
| `rpt_price_vs_2019` | `corridor_sk` | `dim_corridor` | `corridor_sk` |
| `rpt_price_vs_2019` | `operator_sk` | `dim_operator` | `operator_sk` |
| `rpt_supply_by_hour` | `corridor_sk` | `dim_corridor` | `corridor_sk` |
| `rpt_supply_by_hour` | `operator_sk` | `dim_operator` | `operator_sk` |
| `rpt_market_quarter` | `corridor_sk` | `dim_corridor` | `corridor_sk` |
| `rpt_market_quarter` | `operator_sk` | `dim_operator` | `operator_sk` |
| `rpt_market_quarter` | `quarter_date_key` | `dim_date` | `date_key` |
| `fact_ticket_price` | `departure_date_key` | `dim_date` | `date_key` (active) |
| `fact_ticket_price` | `scrape_date_key` | `dim_date` | `date_key` (inactive) |
| `fact_ticket_price` | `corridor_sk`, `operator_sk`, `train_type_sk`, `class_sk`, `fare_sk` | matching `dim_*` | same name |
| `fact_corridor_quarter` | `quarter_date_key`, `corridor_sk`, `operator_sk` | `dim_date`, `dim_corridor`, `dim_operator` | |
| `fact_corridor_revenue_quarter` | `quarter_date_key`, `corridor_sk` | `dim_date`, `dim_corridor` | |
| `fact_price_month` | `month_date_key`, `corridor_sk`, `operator_sk` | `dim_date`, `dim_corridor`, `dim_operator` | |
| `fact_price_month_market` | `month_date_key`, `corridor_sk` | `dim_date`, `dim_corridor` | |
| `fact_service` | `corridor_sk`, `operator_sk` | `dim_corridor`, `dim_operator` | |
| `bridge_operator_corridor_entry` | `corridor_sk`, `operator_sk` | `dim_corridor`, `dim_operator` | |

`rpt_price_vs_2019` has `year` instead of a date key. Relate it to `dim_date` only through a year slicer, or not at all.

## Semantic model (PBIP)

The report is saved as a Power BI Project (`rail_dashboard.pbip`), so the model is plain text (TMDL) in `rail_dashboard.SemanticModel/definition/` and can be reviewed in git. `.pbi/localSettings.json` and `.pbi/cache.abf` (the imported data) are git-ignored: open the project and **Refresh** to load the data from PostgreSQL.

Model settings:

- **Auto date/time off** (`__PBI_TimeIntelligenceEnabled = 0`): no hidden `LocalDateTable_*` tables. All time intelligence goes through `dim_date`.
- **`dim_date` is the date table** (`dataCategory: Time`, key column `date`).
- **Table names** match the database (`fact_corridor_quarter`, not `mart fact_corridor_quarter`).
- **22 relationships**, as in the table above: all many-to-one, single direction, dimension → fact or view. `fact_ticket_price` is not imported.
- **Sorting:** `days_ahead_bucket` by `bucket_sort`, `time_band` by `time_band_sort`.
- **Hidden:** every `*_sk`, `*_key` and `*_sort` column.

## Measures

All measures are in the `_Measures` table, in three display folders. Ratios are always a ratio of sums with `DIVIDE`, never an average of row percentages, so they stay correct at any level of aggregation. Each measure has a description in the model.

| Folder | Measure | DAX | Format |
|---|---|---|---|
| Market | Passengers | `SUM ( fact_corridor_quarter[passengers] )` | `#,0` |
| Market | Market Share | `DIVIDE ( [Passengers], CALCULATE ( [Passengers], REMOVEFILTERS ( dim_operator ), dim_operator[level] = "company" ) )` | `0.0%` |
| Market | Load Factor | `DIVIDE ( SUM ( fact_corridor_quarter[passenger_km] ), SUM ( fact_corridor_quarter[seat_km] ) )` | `0.0%` |
| Market | Passengers PY | `CALCULATE ( [Passengers], DATEADD ( dim_date[date], -1, YEAR ) )` | `#,0` |
| Market | YoY Growth | `DIVIDE ( [Passengers] - [Passengers PY], [Passengers PY] )` | `+0.0%` |
| Market | Share Δ pp | `( [Market Share] − share one year earlier ) × 100`, blank if no prior year | `+0.0 pp` |
| Pricing | Avg Price | `DIVIDE ( SUM ( fact_price_month[avg_price_eur] ), COUNTROWS ( fact_price_month ) )` | `#,0.00 €` |
| Pricing | Market Avg Price | same, on `fact_price_month_market` | `#,0.00 €` |
| Pricing | Price Index vs 2019 | `MAX ( rpt_price_vs_2019[price_index_2019_100] )` | `0.0` |
| Supply | Seats per Day | `SUM ( rpt_supply_by_hour[seats_per_day] )` | `#,0` |
| Supply | Trains per Day | `SUM ( rpt_supply_by_hour[trains_per_day] )` | `#,0.0` |
| Supply | Seat Share by Band | `DIVIDE ( [Seats per Day], CALCULATE ( [Seats per Day], REMOVEFILTERS ( dim_operator ), REMOVEFILTERS ( operator columns of rpt_supply_by_hour ) ) )` | `0.0%` |

Notes:

- **Market Share** removes the operator filter but keeps `dim_operator[level] = "company"`, the level of `fact_corridor_quarter`, so the denominator never mixes Renfe with its brands. It is per corridor: use it with a corridor in context. Across all corridors it is the national share.
- **Operator levels.** `RENFE` (company) is used in volumes, timetables and Kaggle; `RENFE_AVE` / `RENFE_AVLO` (brand) in CNMC prices. No fact mixes both, but a visual combining two facts by operator should filter on `dim_operator[level]`.
- **Time intelligence.** Facts are keyed on the first day of the quarter or month: put `dim_date[year]` and `dim_date[quarter_label]` on the axis. `Passengers PY` is blank before the first CNMC quarter and in an operator's first year on a corridor.
- **Prices.** `Avg Price` and `Market Avg Price` are simple means of monthly prices, as in `rpt_price_vs_2019`; CNMC publishes no volumes per brand to weight them. The market average is a separate table because it cannot be rebuilt from the brand rows.
- **Price Index vs 2019** reads a pre-computed value: use it with one route, operator and year in context.

**Cross-check with SQL.** For one corridor, operator and quarter, `Market Share`, `Load Factor` and `Seat Share by Band` must equal `market_share_pct`, `load_factor_pct` (`rpt_market_quarter`) and `pct_of_band_seats` (`rpt_supply_by_hour`), to the 1 decimal SQL rounds to. Reference values, MAD-BCN, 2026T2:

| Operator | Passengers | Market Share | Load Factor | YoY Growth | Share Δ pp |
|---|---|---|---|---|---|
| Renfe | 2,042,504 | 59.6 % | 85.4 % | −15.3 % | −1.6 |
| Iryo | 849,519 | 24.8 % | 74.4 % | −7.1 % | +1.6 |
| Ouigo | 532,435 | 15.5 % | 92.1 % | −13.5 % | −0.1 |
| Corridor | 3,424,458 | 100 % | 83.1 % | | |

`Share Δ pp` in DAX uses unrounded shares, so it can differ from the table by ±0.1.

## Dashboard (report pages)

The report is in PBIR format (`rail_dashboard.Report/definition/`): one folder per page, one `visual.json` per visual, validated against the official Fabric JSON schemas (`page` 2.1.0, `visualContainer` 2.13.0). Canvas 1280 × 720, 24 px margins. Custom theme `StaticResources/RegisteredResources/rail_theme.json` (Segoe UI, white background, 14 pt titles in #1F2933).

**Operator colours**, fixed per category in every visual with the operator on the axis or legend: Renfe / Renfe AVE #6A2C91 · Renfe AVLO #B38BD0 · Iryo #D0021B · Ouigo #0088CE · Others #9AA0A6. Charts that compare two measures per operator (2019 vs last 4 quarters, trains vs seats) colour the measures instead, in greys.

The report is in English (it is aimed at recruiters); the model culture is `en-US`.

**Format locale.** Month names and decimal separators follow the report setting *Default format string locale*, not the model culture. It is set to **English (United States)** (File → Options and settings → Options → Current file → Regional settings) and saved in the project as `"locale": "en-US"` in `rail_dashboard.Report/definition/report.json`, so the report shows `Jan 2023` and `3.4M` on any computer. Left on *Auto*, it would follow the viewer's Windows settings (`ene 2023`, `56,4%` on a Spanish machine).

Values on the report are shown without decimals (`60%`, `92`, `€85`). The one value that needs a decimal, passengers in millions, is the text measure `Passengers LQ Label`, formatted in DAX with an explicit `en-US` locale (`3.4M`).

| Page | Visuals | Filters |
|---|---|---|
| 1 · Executive summary | Question and answer; three findings, each a panel + heading + cards + note: market vs Renfe growth since 2019; 2025 price index of Renfe AVE, Iryo, Ouigo; Ouigo's share of seats from 20:00 and its load factor | Page filter MAD-BCN (hidden) |
| 2 · Market | Corridor slicer; cards: passengers in the last quarter (`3.4M`, text measure), Renfe share in the last quarter, market vs 2019; stacked area of market share on a continuous date axis, 2018 onwards; columns 2019 vs last 4 quarters by operator; bars of load factor in the last quarter | Slicer on the 5 end-to-end routes |
| 3 · Price war | Corridor slicer; monthly fare lines per brand + market average (dashed grey) since 2022; card with entry and exit dates (`Key Events`, from `bridge_operator_corridor_entry`); bars of the 2025 index vs Renfe 2019 with a constant line at 100 | MAD-BCN, MAD-SVQ, MAD-VLC (hidden page filter) |
| 4 · How Renfe competed in 2019 | Corridor slicer; lines of median Promo fare vs median cheapest available offer by days before departure (31–60 → 0–1); columns of % of trains without Promo; note | MAD-BCN, MAD-SVQ, MAD-VLC |
| 5 · Time bands | Corridor slicer; 100 % stacked columns of seat share by time band and operator (labels without decimals); columns of train share vs seat share ("Frequency is not capacity"); note | Slicer on the 5 end-to-end routes |

**Titles state a conclusion that holds for the corridor selected.** Where the conclusion depends on the corridor, the title is a measure: `Title Load Factor` names the operator with the highest load factor (Ouigo on MAD-BCN, Renfe on MAD-SVQ), and `Title Time Bands` lists the bands where Renfe does not offer the most seats (on MAD-BCN, Late (20h+), led by Ouigo). Fixed titles were checked for every corridor the page allows.

Every page has the sources footer. Every figure on page 1 comes from a measure; none is typed in.

### Dashboard measures (folder `Dashboard`)

| Measure | Definition | MAD-BCN |
|---|---|---|
| Last Quarter Start / Last Quarter | Last quarter with CNMC data in the corridor (ignores date and operator filters) | 2026T2 |
| Passengers L4Q | Passengers in the 4 quarters ending at Last Quarter Start | |
| Passengers 2019 | Passengers in 2019 | |
| Market Growth vs 2019 | `DIVIDE ( L4Q − 2019, 2019 )`, all operators | +62.1 % |
| Renfe Growth vs 2019 | same, Renfe (company) | −3.3 % |
| Passengers LQ / Passengers LQ Label | Passengers in the last quarter; the label is text in millions, `en-US` (`3.4M`) | 3,424,458 |
| Renfe Share LQ | Market Share of Renfe in the last quarter | 59.6 % |
| Market YoY LQ | YoY Growth of all operators in the last quarter | −13.1 % |
| Load Factor LQ | Load Factor in the last quarter, per operator | Ouigo 92.1 % |
| Ouigo Load Factor L4Q | passenger-km / seat-km, Ouigo, last 4 quarters | 88.0 % |
| Ouigo Night Seat Share | Seat Share by Band for Ouigo in the "Late (20h+)" band | 56.4 % |
| Train Share | Trains per Day / Trains per Day of all operators | Ouigo 11.9 % |
| Price Index 2025 (+ Renfe AVE, Iryo, Ouigo) | `rpt_price_vs_2019[price_index_2019_100]`, year 2025 | 91.5 · 76.0 · 64.6 |
| Avg Price Renfe AVE / Renfe AVLO / Iryo / Ouigo | Avg Price for one brand (one line each) | |
| Key Events | Entry and exit dates from `bridge_operator_corridor_entry`, one line per operator | |
| Title Load Factor, Title Time Bands | Dynamic visual titles (see above) | |
| Median Promo Price, Median Cheapest Offer, Trains Without Promo | Pre-computed values of `rpt_booking_curve`; blank unless one corridor is selected, so they are never averaged | |

The values in the last column were checked against the SQL analysis views (q5, q6, q7, q8). `DAXQueries/Dashboard validation.dax` returns them in Power BI Desktop (DAX query view).

## Data notes for report readers

- Kaggle prices are Renfe only, April–December 2019, before Ouigo and Iryo entered.
- CNMC prices include VAT, as published; Kaggle prices too (renfe.com).
- Seats per train in `rpt_supply_by_hour` are estimates (CNMC seat-km / train-km, 2025T3–2026T2).
