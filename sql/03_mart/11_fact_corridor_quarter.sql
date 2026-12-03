-- =============================================================================
-- File:    03_mart/11_fact_corridor_quarter.sql
-- Purpose: CNMC volumes per corridor x operator (company level) x quarter,
--          LD high-speed services. Quarter keyed on its first day.
-- Inputs:  staging.stg_cnmc_operator_quarter, mart dimensions
-- Output:  mart.fact_corridor_quarter
-- =============================================================================

CREATE TABLE mart.fact_corridor_quarter (
    quarter_date_key  int NOT NULL REFERENCES mart.dim_date (date_key),
    corridor_sk       int NOT NULL REFERENCES mart.dim_corridor (corridor_sk),
    operator_sk       int NOT NULL REFERENCES mart.dim_operator (operator_sk),
    passengers        numeric,
    seats_offered     numeric,
    passenger_km      numeric,
    seat_km           numeric,
    train_km          numeric,
    PRIMARY KEY (quarter_date_key, corridor_sk, operator_sk)
);

INSERT INTO mart.fact_corridor_quarter
SELECT to_char(s.quarter_start, 'YYYYMMDD')::int,
       c.corridor_sk, o.operator_sk,
       s.passengers, s.seats_offered, s.passenger_km, s.seat_km, s.train_km
FROM staging.stg_cnmc_operator_quarter s
JOIN mart.dim_corridor c ON c.corridor_key = s.corridor_key
JOIN mart.dim_operator o ON o.operator_code = upper(s.operator);

CREATE INDEX ON mart.fact_corridor_quarter (corridor_sk);
CREATE INDEX ON mart.fact_corridor_quarter (operator_sk);

SELECT staging.log('fact_corridor_quarter', 'rows', count(*)) FROM mart.fact_corridor_quarter;
