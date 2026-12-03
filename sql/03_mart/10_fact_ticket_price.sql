-- =============================================================================
-- File:    03_mart/10_fact_ticket_price.sql
-- Purpose: One row per scraped Renfe ticket price (Kaggle, Apr-Dec 2019,
--          deduplicated in staging). Only rows with a price (is_available).
--          Grain: kaggle_id = train x class x fare x scrape time.
-- Inputs:  staging.stg_ticket_prices, mart dimensions
-- Output:  mart.fact_ticket_price
-- =============================================================================

CREATE TABLE mart.fact_ticket_price (
    kaggle_id           bigint PRIMARY KEY,
    departure_date_key  int      NOT NULL REFERENCES mart.dim_date (date_key),
    scrape_date_key     int      NOT NULL REFERENCES mart.dim_date (date_key),
    corridor_sk         int      NOT NULL REFERENCES mart.dim_corridor (corridor_sk),
    operator_sk         int      NOT NULL REFERENCES mart.dim_operator (operator_sk),
    train_type_sk       int      NOT NULL REFERENCES mart.dim_train_type (train_type_sk),
    class_sk            int      NOT NULL REFERENCES mart.dim_class (class_sk),
    fare_sk             int      NOT NULL REFERENCES mart.dim_fare (fare_sk),
    direction           text     NOT NULL,               -- outbound = from the corridor's first city
    departure_ts        timestamp NOT NULL,
    insert_ts           timestamp NOT NULL,              -- scrape time
    departure_hour      smallint NOT NULL,
    days_ahead          numeric(7,3) NOT NULL CHECK (days_ahead BETWEEN 0 AND 60),
    days_ahead_calendar smallint NOT NULL,
    duration_min        int,
    price_eur           numeric(8,2) NOT NULL CHECK (price_eur > 0)
);

INSERT INTO mart.fact_ticket_price
SELECT s.kaggle_id::bigint,
       to_char(s.departure_date, 'YYYYMMDD')::int,
       to_char(s.scrape_date, 'YYYYMMDD')::int,
       c.corridor_sk,
       o.operator_sk,
       t.train_type_sk,
       cl.class_sk,
       f.fare_sk,
       CASE WHEN s.origin_code = split_part(s.corridor_key, '-', 1) THEN 'outbound' ELSE 'inbound' END,
       s.departure_ts,
       s.scraped_at,
       s.departure_hour,
       s.days_ahead,
       s.days_ahead_calendar,
       s.duration_min,
       s.price_eur
FROM staging.stg_ticket_prices s
JOIN mart.dim_corridor   c  ON c.corridor_key = s.corridor_key
JOIN mart.dim_operator   o  ON o.operator_code = 'RENFE'
JOIN mart.dim_train_type t  ON t.train_type = s.train_type
JOIN mart.dim_class      cl ON cl.seat_class = s.seat_class
                           AND cl.class_restriction = coalesce(s.class_restriction, '')
JOIN mart.dim_fare       f  ON f.fare = s.fare
WHERE s.is_available AND s.price_eur IS NOT NULL;

CREATE INDEX ON mart.fact_ticket_price (departure_date_key);
CREATE INDEX ON mart.fact_ticket_price (scrape_date_key);
CREATE INDEX ON mart.fact_ticket_price (corridor_sk);
CREATE INDEX ON mart.fact_ticket_price (operator_sk);
CREATE INDEX ON mart.fact_ticket_price (train_type_sk);
CREATE INDEX ON mart.fact_ticket_price (class_sk);
CREATE INDEX ON mart.fact_ticket_price (fare_sk);
ANALYZE mart.fact_ticket_price;

SELECT staging.log('fact_ticket_price', 'rows', count(*)) FROM mart.fact_ticket_price;
