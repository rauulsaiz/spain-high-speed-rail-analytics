-- =============================================================================
-- File:    02_staging/04_stg_cnmc_prices.sql
-- Purpose: CNMC average prices by end-to-end route and company (basic tickets
--          captured daily for travel 1-40 days ahead; see docs/data_profile.md,
--          "Decisions"). Renfe is split into brands AVE and AVLO; 'Total' rows
--          are kept and flagged.
-- Inputs:  raw.cnmc_ds24409 (quarterly), raw.cnmc_ds24410 (monthly)
-- Output:  staging.stg_cnmc_price_quarter, staging.stg_cnmc_price_month
-- =============================================================================

DROP TABLE IF EXISTS staging.stg_cnmc_price_quarter;
CREATE TABLE staging.stg_cnmc_price_quarter AS
SELECT
    left(btrim(trimestre), 4)::int                                  AS year,
    right(btrim(trimestre), 1)::int                                 AS quarter,
    make_date(left(btrim(trimestre), 4)::int, 3 * right(btrim(trimestre), 1)::int - 2, 1) AS quarter_start,
    staging.cnmc_corridor_key(trayecto)                             AS corridor_key,
    btrim(trayecto)                                                 AS cnmc_trayecto,
    staging.cnmc_operator(empresa)                                  AS operator,
    CASE btrim(empresa) WHEN 'Renfe-AVE' THEN 'AVE' WHEN 'Renfe-AVLO' THEN 'AVLO'
                        WHEN 'OUIGO' THEN 'Ouigo' ELSE btrim(empresa) END AS brand,
    btrim(empresa) = 'Total'                                        AS is_total,
    staging.cnmc_num(precio_eur)                                    AS avg_price_eur
FROM raw.cnmc_ds24409;
ALTER TABLE staging.stg_cnmc_price_quarter ADD PRIMARY KEY (year, quarter, corridor_key, brand);

DROP TABLE IF EXISTS staging.stg_cnmc_price_month;
CREATE TABLE staging.stg_cnmc_price_month AS
SELECT
    (btrim(mes) || '-01')::date                                     AS month_start,
    staging.cnmc_corridor_key(trayecto)                             AS corridor_key,
    btrim(trayecto)                                                 AS cnmc_trayecto,
    staging.cnmc_operator(empresa)                                  AS operator,
    CASE btrim(empresa) WHEN 'Renfe-AVE' THEN 'AVE' WHEN 'Renfe-AVLO' THEN 'AVLO'
                        WHEN 'OUIGO' THEN 'Ouigo' ELSE btrim(empresa) END AS brand,
    btrim(empresa) = 'Total'                                        AS is_total,
    staging.cnmc_num(precio_eur)                                    AS avg_price_eur
FROM raw.cnmc_ds24410;
ALTER TABLE staging.stg_cnmc_price_month ADD PRIMARY KEY (month_start, corridor_key, brand);

SELECT staging.log('stg_cnmc_price_quarter', 'rows', count(*)) FROM staging.stg_cnmc_price_quarter;
SELECT staging.log('stg_cnmc_price_month', 'rows', count(*)) FROM staging.stg_cnmc_price_month;
SELECT staging.log('stg_cnmc_price_month', 'unmapped', count(*) FILTER (WHERE corridor_key IS NULL OR operator IS NULL))
FROM staging.stg_cnmc_price_month;
-- Finding: last month with an AVLO price on Madrid-Barcelona (YYYYMM)
SELECT staging.log('stg_cnmc_price_month', 'avlo_mad_bcn_last_month_yyyymm', to_char(max(month_start), 'YYYYMM')::numeric)
FROM staging.stg_cnmc_price_month WHERE brand = 'AVLO' AND corridor_key = 'MAD-BCN';
