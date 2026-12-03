-- =============================================================================
-- File:    02_staging/03_stg_cnmc_quarterly.sql
-- Purpose: CNMC quarterly market data, typed ('2025T3' -> year/quarter/date,
--          ',' decimals -> numeric), in two grains, because revenue is only
--          published per corridor and never per operator:
--          a) corridor x operator x quarter: passengers, passenger-km, seats, seat-km, train-km
--          b) corridor x quarter: ticket revenue (Empresa = Total)
--          ds_24408 (the same figures in millions) is used only as a consistency check.
-- Inputs:  raw.cnmc_ds24406, raw.cnmc_ds24408
-- Output:  staging.stg_cnmc_operator_quarter, staging.stg_cnmc_corridor_revenue_quarter
-- =============================================================================

CREATE OR REPLACE FUNCTION staging.cnmc_num(t text) RETURNS numeric
LANGUAGE sql IMMUTABLE AS $$ SELECT nullif(replace(btrim(t), ',', '.'), '')::numeric $$;

CREATE OR REPLACE FUNCTION staging.cnmc_corridor_key(c text) RETURNS text
LANGUAGE sql IMMUTABLE AS $$
    SELECT CASE btrim(c)
        WHEN 'Madrid-Barcelona'      THEN 'MAD-BCN'
        WHEN 'Madrid-Sevilla'        THEN 'MAD-SVQ'
        WHEN 'Madrid-Valencia'       THEN 'MAD-VLC'
        WHEN 'Madrid-Alicante'       THEN 'MAD-ALC'
        WHEN 'Madrid-Málaga/Granada' THEN 'MAD-AGP'
        WHEN 'Madrid-Málaga'         THEN 'MAD-AGP'
        WHEN 'Resto'                 THEN 'RESTO'
        WHEN 'Total'                 THEN 'TOTAL'
    END $$;

CREATE OR REPLACE FUNCTION staging.cnmc_operator(e text) RETURNS text
LANGUAGE sql IMMUTABLE AS $$
    SELECT CASE
        WHEN btrim(e) IN ('Renfe Viajeros', 'Renfe-AVE', 'Renfe-AVLO') THEN 'Renfe'
        WHEN btrim(e) = 'OUIGO'  THEN 'Ouigo'
        WHEN btrim(e) = 'Iryo'   THEN 'Iryo'
        WHEN btrim(e) = 'Total'  THEN 'Total'
    END $$;

-- a) corridor x operator x quarter --------------------------------------------
DROP TABLE IF EXISTS staging.stg_cnmc_operator_quarter;
CREATE TABLE staging.stg_cnmc_operator_quarter AS
SELECT
    left(btrim(trimestre), 4)::int                                  AS year,
    right(btrim(trimestre), 1)::int                                 AS quarter,
    make_date(left(btrim(trimestre), 4)::int, 3 * right(btrim(trimestre), 1)::int - 2, 1) AS quarter_start,
    staging.cnmc_corridor_key(corredor)                             AS corridor_key,
    btrim(corredor)                                                 AS cnmc_corridor,
    staging.cnmc_operator(empresa)                                  AS operator,
    staging.cnmc_num(viajeros)::bigint                              AS passengers,
    staging.cnmc_num(viajeros_km)::bigint                           AS passenger_km,
    staging.cnmc_num(plazas_ofertadas)::bigint                      AS seats_offered,      -- from 2018T1
    staging.cnmc_num(plazas_km)::bigint                             AS seat_km,
    staging.cnmc_num(tren_km)::bigint                               AS train_km
FROM raw.cnmc_ds24406
WHERE btrim(tipo_producto) = 'LD AV'
  AND btrim(empresa) <> 'Total';

ALTER TABLE staging.stg_cnmc_operator_quarter ADD PRIMARY KEY (year, quarter, corridor_key, operator);

-- b) corridor x quarter revenue ------------------------------------------------
DROP TABLE IF EXISTS staging.stg_cnmc_corridor_revenue_quarter;
CREATE TABLE staging.stg_cnmc_corridor_revenue_quarter AS
SELECT
    left(btrim(trimestre), 4)::int                                  AS year,
    right(btrim(trimestre), 1)::int                                 AS quarter,
    make_date(left(btrim(trimestre), 4)::int, 3 * right(btrim(trimestre), 1)::int - 2, 1) AS quarter_start,
    staging.cnmc_corridor_key(corredor)                             AS corridor_key,
    btrim(corredor)                                                 AS cnmc_corridor,
    staging.cnmc_num(ingresos_eur)                                  AS revenue_eur         -- from 2018T1
FROM raw.cnmc_ds24406
WHERE btrim(tipo_producto) = 'LD AV'
  AND btrim(empresa) = 'Total'
  AND staging.cnmc_num(ingresos_eur) IS NOT NULL;

ALTER TABLE staging.stg_cnmc_corridor_revenue_quarter ADD PRIMARY KEY (year, quarter, corridor_key);

-- Checks -----------------------------------------------------------------------
SELECT staging.log('stg_cnmc_operator_quarter', 'rows', count(*)) FROM staging.stg_cnmc_operator_quarter;
SELECT staging.log('stg_cnmc_operator_quarter', 'unmapped_corridor_or_operator',
                   count(*) FILTER (WHERE corridor_key IS NULL OR operator IS NULL)) FROM staging.stg_cnmc_operator_quarter;
SELECT staging.log('stg_cnmc_corridor_revenue_quarter', 'rows', count(*)) FROM staging.stg_cnmc_corridor_revenue_quarter;
SELECT staging.log('stg_cnmc_operator_quarter', 'max_abs_diff_passengers_vs_ds24408_millions',
                   max(abs(o.passengers / 1e6 - staging.cnmc_num(r.viajeros_mill))))
FROM staging.stg_cnmc_operator_quarter o
JOIN raw.cnmc_ds24408 r
  ON staging.cnmc_corridor_key(r.corredor) = o.corridor_key
 AND staging.cnmc_operator(r.empresa) = o.operator
 AND btrim(r.trimestre) = o.year || 'T' || o.quarter;
SELECT staging.log('stg_cnmc_operator_quarter', 'ds24408_rows_without_match', count(*))
FROM raw.cnmc_ds24408 r
LEFT JOIN staging.stg_cnmc_operator_quarter o
  ON staging.cnmc_corridor_key(r.corredor) = o.corridor_key
 AND staging.cnmc_operator(r.empresa) = o.operator
 AND btrim(r.trimestre) = o.year || 'T' || o.quarter
WHERE o.year IS NULL;
