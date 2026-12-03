-- =============================================================================
-- File:    02_staging/02_stg_ticket_prices.sql
-- Purpose: Clean Kaggle Renfe ticket prices for the 2019 baseline:
--          - keep scrapes and departures in Apr-Dec 2019 (2020 excluded: COVID);
--          - remove exact duplicates (all columns except id; lowest id kept);
--          - check the 2019 counts against Zenodo (a subset of Kaggle);
--          - type every column, normalise names, attach the corridor mapping;
--          - derive lead time, duration and time of day; flag availability.
-- Inputs:  raw.kaggle_trips, staging.stg_corridor_mapping
-- Output:  staging.stg_ticket_prices
--          (1 row = 1 observed price of one train x class x fare at one scrape)
-- =============================================================================

SET work_mem = '512MB';

-- 1. 2019 window, still as raw text --------------------------------------------
DROP TABLE IF EXISTS pg_temp.k2019;
CREATE TEMP TABLE k2019 AS
SELECT *
FROM raw.kaggle_trips
WHERE insert_date < '2020-01-01'
  AND departure  >= '2019-04-01' AND departure < '2020-01-01';

SELECT staging.log('stg_ticket_prices', 'raw_rows_total', count(*)) FROM raw.kaggle_trips;
SELECT staging.log('stg_ticket_prices', 'raw_rows_2019_window', count(*)) FROM k2019;

-- 2. Exact duplicates: same value in every column except id -------------------
DROP TABLE IF EXISTS pg_temp.k2019_dedup;
CREATE TEMP TABLE k2019_dedup AS
SELECT min(id::bigint) AS id, company, origin, destination, departure, arrival, duration,
       vehicle_type, vehicle_class, price, fare, seats, meta, insert_date
FROM k2019
GROUP BY company, origin, destination, departure, arrival, duration,
         vehicle_type, vehicle_class, price, fare, seats, meta, insert_date;

SELECT staging.log('stg_ticket_prices', 'rows_after_dedup', count(*)) FROM k2019_dedup;
SELECT staging.log('stg_ticket_prices', 'duplicates_removed',
                   (SELECT count(*) FROM k2019) - (SELECT count(*) FROM k2019_dedup));

-- 3. Zenodo check. Zenodo = scrapes up to 2019-08-22 19:06:26 on 8 routes:
--    7,671,354 rows, 7,659,524 distinct (docs/data_profile.md). Same window here,
--    without the departure filter (Zenodo does not apply it).
SELECT staging.log('stg_ticket_prices', 'zenodo_window_kaggle_rows', count(*))
FROM raw.kaggle_trips
WHERE insert_date <= '2019-08-22 19:06:26'
  AND origin || '-' || destination IN ('MADRID-BARCELONA','BARCELONA-MADRID','MADRID-SEVILLA','SEVILLA-MADRID',
                                       'MADRID-VALENCIA','VALENCIA-MADRID','MADRID-PONFERRADA','PONFERRADA-MADRID');
SELECT staging.log('stg_ticket_prices', 'zenodo_window_kaggle_distinct_rows', count(*))
FROM (
    SELECT 1
    FROM raw.kaggle_trips
    WHERE insert_date <= '2019-08-22 19:06:26'
      AND origin || '-' || destination IN ('MADRID-BARCELONA','BARCELONA-MADRID','MADRID-SEVILLA','SEVILLA-MADRID',
                                           'MADRID-VALENCIA','VALENCIA-MADRID','MADRID-PONFERRADA','PONFERRADA-MADRID')
    GROUP BY company, origin, destination, departure, arrival, duration,
             vehicle_type, vehicle_class, price, fare, seats, meta, insert_date
) z;

-- 4. Typed and cleaned table ---------------------------------------------------
DROP TABLE IF EXISTS staging.stg_ticket_prices;
CREATE TABLE staging.stg_ticket_prices AS
WITH typed AS (
    SELECT
        k.id                                                        AS kaggle_id,
        k.insert_date::timestamp                                    AS scraped_at,
        k.departure::timestamp                                      AS departure_ts,
        k.arrival::timestamp                                        AS arrival_ts,
        k.origin || '-' || k.destination                            AS kaggle_route,
        -- city names without accents, one alias (CASTELLO -> CASTELLON)
        regexp_replace(translate(upper(k.origin), 'ÁÉÍÓÚÜÑ', 'AEIOUUN'), '^CASTELLO$', 'CASTELLON')      AS origin_city,
        regexp_replace(translate(upper(k.destination), 'ÁÉÍÓÚÜÑ', 'AEIOUUN'), '^CASTELLO$', 'CASTELLON') AS destination_city,
        upper(btrim(k.vehicle_type))                                AS train_type,       -- 'Intercity' -> 'INTERCITY'
        btrim(k.vehicle_class)                                      AS class_raw,
        btrim(k.fare)                                               AS fare,
        k.price::numeric(8, 2)                                      AS price_eur
    FROM k2019_dedup k
    WHERE k.departure >= k.insert_date                              -- drop observations of trains already departed
      AND (k.price IS NULL OR k.price::numeric > 0)                 -- drop price = 0 (invalid)
),
stations AS (
    SELECT t.*,
           -- Tarragona: AVE/AV trains -> Camp de Tarragona (007104104), others -> Tarragona (007171500)
           CASE WHEN t.train_type LIKE 'AVE%' OR t.train_type LIKE 'AV %' THEN '007104104' ELSE '007171500' END AS tarragona_uic
    FROM typed t
)
SELECT
    s.kaggle_id,
    s.scraped_at,
    s.scraped_at::date                                              AS scrape_date,
    s.departure_ts,
    s.departure_ts::date                                            AS departure_date,
    s.arrival_ts,
    round(extract(epoch FROM s.departure_ts - s.scraped_at) / 86400.0, 3)::numeric(7, 3) AS days_ahead,
    (s.departure_ts::date - s.scraped_at::date)                     AS days_ahead_calendar,
    round(extract(epoch FROM s.arrival_ts - s.departure_ts) / 60.0)::int                 AS duration_min,
    extract(hour FROM s.departure_ts)::int                          AS departure_hour,
    extract(isodow FROM s.departure_ts)::int                        AS departure_isodow,  -- 1 = Monday
    -- route and corridor
    s.kaggle_route,
    s.origin_city,
    s.destination_city,
    m.corridor_key,
    m.origin_code,
    m.destination_code,
    m.cnmc_corridor,
    m.cnmc_trayecto,
    m.is_ld_av_corridor,
    m.is_endpoint_route,
    CASE WHEN s.origin_city = 'TARRAGONA' THEN s.tarragona_uic
         ELSE array_to_string(m.origin_uics, '|') END               AS origin_uics,
    CASE WHEN s.destination_city = 'TARRAGONA' THEN s.tarragona_uic
         ELSE array_to_string(m.destination_uics, '|') END          AS destination_uics,
    -- product
    s.train_type,
    s.train_type LIKE '%-%'                                         AS is_connection,     -- e.g. AVE-LD: two trains, one ticket
    -- class: split the 'Sólo plaza H' (wheelchair space only) suffix
    nullif(btrim(regexp_replace(s.class_raw, 'Sólo plaza H$', '')), '') AS seat_class,
    CASE WHEN s.class_raw LIKE '%Sólo plaza H' THEN 'Sólo plaza H' END AS class_restriction,
    s.class_raw LIKE '% - %'                                        AS is_mixed_class,    -- different class per leg
    s.fare,
    CASE
        WHEN s.fare IN ('Promo', 'Promo +')                                           THEN 'Promo'
        WHEN s.fare IN ('Flexible', 'Individual-Flexible', 'Doble Familiar-Flexible') THEN 'Flexible'
        WHEN s.fare = 'Adulto ida'                                                    THEN 'Adulto ida'
        WHEN s.fare IS NULL                                                           THEN NULL
        ELSE 'Other'                                                                  -- Mesa, Grupos Ida, 4x100, COD.PROMOCIONAL
    END                                                             AS fare_family,
    s.price_eur,
    s.class_raw IS NOT NULL                                         AS is_offer_row,      -- false: train listed, nothing on sale
    s.price_eur IS NOT NULL                                         AS is_available       -- false: class/fare sold out or not offered
FROM stations s
LEFT JOIN staging.stg_corridor_mapping m ON m.kaggle_route = s.kaggle_route;

SELECT staging.log('stg_ticket_prices', 'removed_negative_lead_time', count(*))
FROM k2019_dedup WHERE departure < insert_date;
SELECT staging.log('stg_ticket_prices', 'removed_price_zero', count(*))
FROM k2019_dedup WHERE price::numeric <= 0 AND departure >= insert_date;
SELECT staging.log('stg_ticket_prices', 'rows', count(*)) FROM staging.stg_ticket_prices;
SELECT staging.log('stg_ticket_prices', 'rows_unmapped_route', count(*) FILTER (WHERE corridor_key IS NULL)) FROM staging.stg_ticket_prices;
SELECT staging.log('stg_ticket_prices', 'routes', count(DISTINCT kaggle_route)) FROM staging.stg_ticket_prices;
SELECT staging.log('stg_ticket_prices', 'pct_available', round(100.0 * avg(is_available::int), 2)) FROM staging.stg_ticket_prices;
SELECT staging.log('stg_ticket_prices', 'pct_no_offer', round(100.0 * avg((NOT is_offer_row)::int), 2)) FROM staging.stg_ticket_prices;
SELECT staging.log('stg_ticket_prices', 'max_days_ahead', max(days_ahead)) FROM staging.stg_ticket_prices;
SELECT staging.log('stg_ticket_prices', 'last_scrape_yyyymmdd', to_char(max(scrape_date), 'YYYYMMDD')::numeric) FROM staging.stg_ticket_prices;

CREATE INDEX ON staging.stg_ticket_prices (corridor_key, departure_date);
CREATE INDEX ON staging.stg_ticket_prices (scrape_date);
ANALYZE staging.stg_ticket_prices;

DROP TABLE k2019;
DROP TABLE k2019_dedup;
