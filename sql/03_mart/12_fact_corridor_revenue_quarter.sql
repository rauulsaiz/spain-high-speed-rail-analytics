-- =============================================================================
-- File:    03_mart/12_fact_corridor_revenue_quarter.sql
-- Purpose: CNMC revenue per corridor x quarter (all operators together; CNMC
--          does not publish revenue per operator). From 2018T1. Includes RESTO.
-- Inputs:  staging.stg_cnmc_corridor_revenue_quarter, mart dimensions
-- Output:  mart.fact_corridor_revenue_quarter
-- =============================================================================

CREATE TABLE mart.fact_corridor_revenue_quarter (
    quarter_date_key  int NOT NULL REFERENCES mart.dim_date (date_key),
    corridor_sk       int NOT NULL REFERENCES mart.dim_corridor (corridor_sk),
    revenue_eur       numeric NOT NULL,
    PRIMARY KEY (quarter_date_key, corridor_sk)
);

INSERT INTO mart.fact_corridor_revenue_quarter
SELECT to_char(s.quarter_start, 'YYYYMMDD')::int, c.corridor_sk, s.revenue_eur
FROM staging.stg_cnmc_corridor_revenue_quarter s
JOIN mart.dim_corridor c ON c.corridor_key = s.corridor_key;

CREATE INDEX ON mart.fact_corridor_revenue_quarter (corridor_sk);

SELECT staging.log('fact_corridor_revenue_quarter', 'rows', count(*)) FROM mart.fact_corridor_revenue_quarter;
