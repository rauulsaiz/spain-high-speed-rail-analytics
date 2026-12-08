-- =============================================================================
-- File:    03_mart/13_fact_price_month.sql
-- Purpose: CNMC average basic-ticket price per route x operator brand x month
--          (Nov 2022 on, VAT included). Renfe is split into AVE and AVLO.
--          CNMC's all-operator figure ('TOTAL') goes to
--          mart.fact_price_month_market (corridor x month, no operator): it is
--          a weighted average that cannot be rebuilt from the brand rows.
-- Inputs:  staging.stg_cnmc_price_month, mart dimensions
-- Output:  mart.fact_price_month, mart.fact_price_month_market
-- =============================================================================

CREATE TABLE mart.fact_price_month (
    month_date_key  int NOT NULL REFERENCES mart.dim_date (date_key),
    corridor_sk     int NOT NULL REFERENCES mart.dim_corridor (corridor_sk),
    operator_sk     int NOT NULL REFERENCES mart.dim_operator (operator_sk),
    avg_price_eur   numeric(8,2) NOT NULL CHECK (avg_price_eur > 0),
    PRIMARY KEY (month_date_key, corridor_sk, operator_sk)
);

INSERT INTO mart.fact_price_month
SELECT to_char(s.month_start, 'YYYYMMDD')::int, c.corridor_sk, o.operator_sk, s.avg_price_eur
FROM staging.stg_cnmc_price_month s
JOIN mart.dim_corridor c ON c.corridor_key = s.corridor_key
JOIN mart.dim_operator o ON o.operator_code = CASE s.brand WHEN 'AVE'  THEN 'RENFE_AVE'
                                                           WHEN 'AVLO' THEN 'RENFE_AVLO'
                                                           ELSE upper(s.brand) END
WHERE upper(s.brand) <> 'TOTAL';

CREATE TABLE mart.fact_price_month_market (
    month_date_key  int NOT NULL REFERENCES mart.dim_date (date_key),
    corridor_sk     int NOT NULL REFERENCES mart.dim_corridor (corridor_sk),
    avg_price_eur   numeric(8,2) NOT NULL CHECK (avg_price_eur > 0),
    PRIMARY KEY (month_date_key, corridor_sk)
);

INSERT INTO mart.fact_price_month_market
SELECT to_char(s.month_start, 'YYYYMMDD')::int, c.corridor_sk, s.avg_price_eur
FROM staging.stg_cnmc_price_month s
JOIN mart.dim_corridor c ON c.corridor_key = s.corridor_key
WHERE upper(s.brand) = 'TOTAL';

CREATE INDEX ON mart.fact_price_month (corridor_sk);
CREATE INDEX ON mart.fact_price_month (operator_sk);

SELECT staging.log('fact_price_month', 'rows', count(*)) FROM mart.fact_price_month;
SELECT staging.log('fact_price_month_market', 'rows', count(*)) FROM mart.fact_price_month_market;
