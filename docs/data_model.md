# Data model (`mart` schema)

A star schema with **3 fact tables** and **6 dimensions**.

> ⚠️ **Columns are provisional: to be confirmed after EDA.**

```mermaid
erDiagram
    DIM_DATE ||--o{ FACT_TICKET_PRICE : "departure_date"
    DIM_CORRIDOR ||--o{ FACT_TICKET_PRICE : ""
    DIM_OPERATOR ||--o{ FACT_TICKET_PRICE : ""
    DIM_TRAIN_TYPE ||--o{ FACT_TICKET_PRICE : ""
    DIM_CLASS ||--o{ FACT_TICKET_PRICE : ""
    DIM_FARE ||--o{ FACT_TICKET_PRICE : ""

    DIM_DATE ||--o{ FACT_CORRIDOR_QUARTER : "quarter"
    DIM_CORRIDOR ||--o{ FACT_CORRIDOR_QUARTER : ""
    DIM_OPERATOR ||--o{ FACT_CORRIDOR_QUARTER : ""

    DIM_DATE ||--o{ FACT_SERVICE : "service_date"
    DIM_CORRIDOR ||--o{ FACT_SERVICE : ""
    DIM_OPERATOR ||--o{ FACT_SERVICE : ""
    DIM_TRAIN_TYPE ||--o{ FACT_SERVICE : ""

    DIM_DATE {
        int date_key PK "to be confirmed after EDA"
        date full_date
        int day_of_week
        boolean is_weekend
        int month
        int quarter
        int year
        boolean is_holiday
    }
    DIM_CORRIDOR {
        int corridor_key PK "to be confirmed after EDA"
        string corridor_code
        string origin_city
        string destination_city
        numeric distance_km
    }
    DIM_OPERATOR {
        int operator_key PK "to be confirmed after EDA"
        string operator_name
        boolean is_incumbent
        date market_entry_date
    }
    DIM_TRAIN_TYPE {
        int train_type_key PK "to be confirmed after EDA"
        string train_type
        boolean is_high_speed
    }
    DIM_CLASS {
        int class_key PK "to be confirmed after EDA"
        string class_name
        int class_rank
    }
    DIM_FARE {
        int fare_key PK "to be confirmed after EDA"
        string fare_name
        boolean is_flexible
    }
    FACT_TICKET_PRICE {
        bigint ticket_price_id PK "to be confirmed after EDA"
        int departure_date_key FK
        int corridor_key FK
        int operator_key FK
        int train_type_key FK
        int class_key FK
        int fare_key FK
        timestamp scraped_at
        timestamp departure_ts
        int days_before_departure
        int duration_min
        numeric price_eur
    }
    FACT_CORRIDOR_QUARTER {
        int date_key FK "to be confirmed after EDA"
        int corridor_key FK
        int operator_key FK
        bigint passengers
        bigint seats_offered
        numeric passenger_km
        numeric revenue_eur
    }
    FACT_SERVICE {
        bigint service_id PK "to be confirmed after EDA"
        int date_key FK
        int corridor_key FK
        int operator_key FK
        int train_type_key FK
        time departure_time
        time arrival_time
        int duration_min
        string time_slot
    }
```

## Grain (provisional)

| Fact | Grain |
|------|-------|
| `fact_ticket_price` | one observed price per scrape × train × class × fare |
| `fact_corridor_quarter` | one row per corridor × operator × quarter |
| `fact_service` | one scheduled train service per date (GTFS) |
