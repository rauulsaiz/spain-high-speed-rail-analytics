# Data model (`mart` schema)

A star schema with **5 fact tables** and **6 dimensions**, built by `sql/03_mart/` (run in file order) and checked by `sql/tests/data_quality_checks.sql`.

```mermaid
erDiagram
    DIM_DATE ||--o{ FACT_TICKET_PRICE : "departure / scrape date"
    DIM_CORRIDOR ||--o{ FACT_TICKET_PRICE : ""
    DIM_OPERATOR ||--o{ FACT_TICKET_PRICE : ""
    DIM_TRAIN_TYPE ||--o{ FACT_TICKET_PRICE : ""
    DIM_CLASS ||--o{ FACT_TICKET_PRICE : ""
    DIM_FARE ||--o{ FACT_TICKET_PRICE : ""

    DIM_DATE ||--o{ FACT_CORRIDOR_QUARTER : "quarter start"
    DIM_CORRIDOR ||--o{ FACT_CORRIDOR_QUARTER : ""
    DIM_OPERATOR ||--o{ FACT_CORRIDOR_QUARTER : ""

    DIM_DATE ||--o{ FACT_CORRIDOR_REVENUE_QUARTER : "quarter start"
    DIM_CORRIDOR ||--o{ FACT_CORRIDOR_REVENUE_QUARTER : ""

    DIM_DATE ||--o{ FACT_PRICE_MONTH : "month start"
    DIM_CORRIDOR ||--o{ FACT_PRICE_MONTH : ""
    DIM_OPERATOR ||--o{ FACT_PRICE_MONTH : ""

    DIM_CORRIDOR ||--o{ FACT_SERVICE : ""
    DIM_OPERATOR ||--o{ FACT_SERVICE : ""

    DIM_DATE {
        int date_key PK "YYYYMMDD"
        date date
        smallint year
        smallint quarter
        text quarter_label "YYYYTn"
        date quarter_start
        smallint month
        date month_start
        smallint iso_dow
        text day_name
        boolean is_weekend
        boolean is_holiday "fixed national holidays"
    }
    DIM_CORRIDOR {
        int corridor_sk PK
        text corridor_key UK "e.g. MAD-BCN"
        text origin_code
        text destination_code
        text cnmc_corridor
        text cnmc_trayecto "5 end-to-end routes only"
        boolean is_ld_av_corridor
        boolean is_endpoint_route
    }
    DIM_OPERATOR {
        int operator_sk PK
        text operator_code UK "RENFE, RENFE_AVE, RENFE_AVLO, IRYO, OUIGO"
        text operator_name
        text company
        text parent_company
        text level "company / brand"
        text business_model
        date entry_date
    }
    DIM_TRAIN_TYPE {
        int train_type_sk PK
        text train_type UK
        text product_family
        boolean is_high_speed
        boolean is_connection
    }
    DIM_CLASS {
        int class_sk PK
        text seat_class
        text class_restriction
        text class_group
        smallint class_rank
    }
    DIM_FARE {
        int fare_sk PK
        text fare UK
        text fare_family "Promo / Flexible / Adulto ida / Other"
        boolean is_refundable
    }
    FACT_TICKET_PRICE {
        bigint kaggle_id PK
        int departure_date_key FK
        int scrape_date_key FK
        int corridor_sk FK
        int operator_sk FK
        int train_type_sk FK
        int class_sk FK
        int fare_sk FK
        text direction
        timestamp departure_ts
        timestamp insert_ts
        smallint departure_hour
        numeric days_ahead "0-60"
        int duration_min
        numeric price_eur "> 0"
    }
    FACT_CORRIDOR_QUARTER {
        int quarter_date_key PK,FK
        int corridor_sk PK,FK
        int operator_sk PK,FK
        numeric passengers
        numeric seats_offered
        numeric passenger_km
        numeric seat_km
        numeric train_km
    }
    FACT_CORRIDOR_REVENUE_QUARTER {
        int quarter_date_key PK,FK
        int corridor_sk PK,FK
        numeric revenue_eur
    }
    FACT_PRICE_MONTH {
        int month_date_key PK,FK
        int corridor_sk PK,FK
        int operator_sk PK,FK
        numeric avg_price_eur
    }
    FACT_SERVICE {
        int service_sk PK
        text source "merits / gtfs_renfe"
        int operator_sk FK
        int corridor_sk FK
        text direction
        smallint iso_dow
        smallint departure_hour
        int train_days
        int n_days
        numeric avg_trains_per_day
        numeric seats_per_train "estimate from CNMC"
        numeric est_seats_per_day
    }
```

## Grain and sources

| Fact | Grain | Source |
|------|-------|--------|
| `fact_ticket_price` | one observed price per train × class × fare × scrape (available prices only) | Kaggle, Apr–Dec 2019, deduplicated |
| `fact_corridor_quarter` | corridor × operator (company) × quarter | CNMC, LD high speed, 2016+ |
| `fact_corridor_revenue_quarter` | corridor × quarter, all operators | CNMC, 2018+ (revenue is not published per operator) |
| `fact_price_month` | route × operator brand × month | CNMC basic-ticket prices, Nov 2022+, VAT included |
| `fact_price_month_market` | route × month, all operators | CNMC market-average basic-ticket price (CNMC 'Total'); not derivable from the brand rows |
| `fact_service` | source × operator × corridor × direction × day of week × departure hour | MERITS (Renfe, Iryo, Ouigo) and Renfe GTFS |

## Notes

- **Operator levels.** CNMC volumes and timetables are per company (`RENFE`); CNMC prices split Renfe into `RENFE_AVE` and `RENFE_AVLO`. Each fact uses one level for Renfe (company in volumes, timetables and Kaggle; brand in CNMC prices), so Renfe is never counted twice within a fact; don't mix facts on `operator_sk` without filtering on `level`. The CNMC market total is not an operator: it is in `fact_price_month_market`.
- **Corridors.** One row per city pair, both directions; facts carry `direction` where it exists. CNMC facts attach to the end-to-end pair (e.g. `MAD-BCN` holds the whole Madrid–Barcelona corridor). `RESTO` holds CNMC's "other corridors" revenue.
- **Seats per train** in `fact_service` are an estimate: CNMC seat-km / train-km for the same corridor and operator, averaged over 2025T3–2026T2. Timetables carry no capacity.
- **Do not add `fact_service` across sources**: MERITS and GTFS both cover Renfe; use `source = 'merits'` to compare operators.
