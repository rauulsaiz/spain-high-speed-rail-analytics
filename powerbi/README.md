# Power BI

The report reads the `mart` schema of the local PostgreSQL database. All complex metrics (medians, shares, load factors, indices) are calculated in SQL. **Power BI only filters and sums them. Do not rebuild these metrics in DAX.**

## Build order (before refreshing Power BI)

```bash
python scripts/run_sql.py sql/03_mart        # star schema
python scripts/run_sql.py sql/04_analysis    # q1-q8 analysis views (used by the tests)
python scripts/run_sql.py sql/05_reporting   # rpt_* views for Power BI
python scripts/run_sql.py sql/tests          # data quality + reporting checks
```

Rebuilding `sql/03_mart` drops the facts with `CASCADE`, which also drops the `rpt_*` views. Always re-run `sql/05_reporting` afterwards.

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
| `rpt_booking_curve` | corridor × days-ahead bucket (Renfe 2019, direct AVE) | `median_promo_price_eur`, `median_cheapest_offer_eur`, `pct_trains_without_promo`, `promo_price_observations`, `train_day_observations`, `bucket_sort` | materialized (17 s as a view) |
| `rpt_price_vs_2019` | route × operator brand × year (Apr–Sep) | `avg_price_eur`, `renfe_2019_base_eur`, `price_index_2019_100`, `months_covered`, `operator_group` | materialized (15 s as a view) |
| `rpt_supply_by_hour` | corridor × operator × time band (MERITS 2026) | `trains_per_day`, `seats_per_day`, `pct_of_band_seats`, `time_band_sort`, `operator_group` | view |
| `rpt_market_quarter` | corridor × operator × quarter (CNMC) | `passengers`, `seats_offered`, `load_factor_pct`, `market_share_pct`, `entrants_present`, `period`, `operator_is_active_entrant`, `operator_group` | view |

Sort the text columns by their `_sort` column (`days_ahead_bucket` by `bucket_sort`, `time_band` by `time_band_sort`).

`operator_group` shows Iryo on MAD–ALC as `OTHERS` (4 % of passengers). Use it as the legend on per-operator visuals.

### Dimensions

`dim_date`, `dim_corridor`, `dim_operator`, plus `dim_train_type`, `dim_class` and `dim_fare` if the page needs Kaggle detail.

### Facts (optional, for drill-down)

| Table | Note |
|---|---|
| `fact_corridor_quarter`, `fact_corridor_revenue_quarter`, `fact_price_month`, `fact_service` | small, safe to import |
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
| `fact_service` | `corridor_sk`, `operator_sk` | `dim_corridor`, `dim_operator` | |
| `bridge_operator_corridor_entry` | `corridor_sk`, `operator_sk` | `dim_corridor`, `dim_operator` | |

`rpt_price_vs_2019` has `year` instead of a date key. Relate it to `dim_date` only through a year slicer, or not at all.

## Measures

Only simple aggregations over pre-computed columns, for example:

| Measure | DAX |
|---|---|
| `Passengers` | `SUM(rpt_market_quarter[passengers])` |
| `Seats per Day` | `SUM(rpt_supply_by_hour[seats_per_day])` |

Do not average `market_share_pct`, `load_factor_pct` or the medians across rows. Filter to one corridor and period, or use the value as it is.

## Data notes for report readers

- Kaggle prices are Renfe only, April–December 2019, before Ouigo and Iryo entered.
- CNMC prices include VAT, as published; Kaggle prices too (renfe.com).
- Seats per train in `rpt_supply_by_hour` are estimates (CNMC seat-km / train-km, 2025T3–2026T2).
