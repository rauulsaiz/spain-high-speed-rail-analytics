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

## Measures

Create these in a `_Measures` table. Ratios are always a ratio of sums, never an average of row percentages, so they stay correct at any level of aggregation.

```dax
Passengers     = SUM ( fact_corridor_quarter[passengers] )
Passenger km   = SUM ( fact_corridor_quarter[passenger_km] )
Seat km        = SUM ( fact_corridor_quarter[seat_km] )

Market Share   = DIVIDE ( [Passengers], CALCULATE ( [Passengers], ALL ( dim_operator ) ) )
Load Factor    = DIVIDE ( [Passenger km], [Seat km] )

Passengers PY  = CALCULATE ( [Passengers], DATEADD ( dim_date[date], -1, YEAR ) )
YoY Growth     = DIVIDE ( [Passengers] - [Passengers PY], [Passengers PY] )
Share PY       = CALCULATE ( [Market Share], DATEADD ( dim_date[date], -1, YEAR ) )
Share Δ pp     = ( [Market Share] - [Share PY] ) * 100
```

Notes:

- `fact_corridor_quarter` holds company-level rows only (Renfe, Ouigo, Iryo), and `dim_operator` has no market-total row, so `ALL ( dim_operator )` gives the corridor total.
- `dim_operator` mixes levels: `RENFE` (company) in volumes, timetables and Kaggle; `RENFE_AVE` / `RENFE_AVLO` (brand) in CNMC prices. No fact mixes both, but a visual combining two facts by operator should filter on `dim_operator[level]`.
- Market share is per corridor: use it with a corridor in context. Across all corridors it becomes the national share.
- The time-intelligence measures need `dim_date` marked as the date table. Facts are keyed on the first day of the quarter, so put `dim_date[year]` and `dim_date[quarter_label]` on the axis.
- `Passengers PY` is blank before the first CNMC quarter and for an operator's first year on a corridor, so `YoY Growth` is blank there too.

**Cross-check with SQL.** For one corridor, operator and quarter, `Market Share` × 100 and `Load Factor` × 100 must equal `rpt_market_quarter[market_share_pct]` and `[load_factor_pct]` (to the 1 decimal SQL rounds to). Do not average `market_share_pct`, `load_factor_pct` or the medians across rows: use the DAX measures for any aggregate.

For the other views, only simple sums are safe, for example `Seats per Day = SUM ( rpt_supply_by_hour[seats_per_day] )`.

## Data notes for report readers

- Kaggle prices are Renfe only, April–December 2019, before Ouigo and Iryo entered.
- CNMC prices include VAT, as published; Kaggle prices too (renfe.com).
- Seats per train in `rpt_supply_by_hour` are estimates (CNMC seat-km / train-km, 2025T3–2026T2).
