-- =============================================================================
-- File:    02_staging/06_stg_merits_services.sql
-- Purpose: MERITS services (Renfe 1171, Iryo 3860, Ouigo 3780; RICS codes checked
--          against the ERA register) on the 5 CNMC end-to-end routes, one row per
--          train x origin/destination pair x service date (day bitmap expanded).
--          Same layout as stg_gtfs_services.
-- Inputs:  raw.merits_services
-- Output:  staging.stg_merits_services
-- =============================================================================

DROP TABLE IF EXISTS staging.stg_merits_services;
CREATE TABLE staging.stg_merits_services AS
WITH m AS (
    SELECT btrim(operator)                                  AS operator,
           btrim(train_number)                              AS train_number,
           btrim(corridor_key)                              AS corridor_key,
           btrim(origin_uic)                                AS origin_uic,
           btrim(origin_name)                               AS origin_name,
           btrim(destination_uic)                           AS destination_uic,
           btrim(destination_name)                          AS destination_name,
           btrim(departure_time)                            AS departure_time,
           coalesce(nullif(btrim(departure_day_offset), '')::int, 0) AS day_offset,
           btrim(valid_from)::date                          AS valid_from,
           btrim(valid_to)::date                            AS valid_to,
           nullif(btrim(days_bitmap), '')                   AS days_bitmap
    FROM raw.merits_services
)
SELECT
    'merits'::text                                                  AS source,
    m.operator,
    m.train_number,
    NULL::text                                                      AS product,
    m.corridor_key,
    CASE WHEN m.origin_name LIKE 'MADRID%' THEN 'outbound' ELSE 'inbound' END AS direction,
    m.origin_uic,
    m.origin_name,
    m.destination_uic,
    m.destination_name,
    d::date                                                         AS service_date,
    extract(isodow FROM d)::int                                     AS service_isodow,
    (m.departure_time || ':00')::interval + make_interval(days => m.day_offset) AS departure_time,
    split_part(m.departure_time, ':', 1)::int                       AS departure_hour
FROM m,
     generate_series(m.valid_from, m.valid_to, interval '1 day') AS d
WHERE m.days_bitmap IS NULL
   OR substr(m.days_bitmap, (d::date - m.valid_from) + 1, 1) = '1';

SELECT staging.log('stg_merits_services', 'rows', count(*)) FROM staging.stg_merits_services;
SELECT staging.log('stg_merits_services', 'first_date_yyyymmdd', to_char(min(service_date), 'YYYYMMDD')::numeric)
FROM staging.stg_merits_services;
SELECT staging.log('stg_merits_services', 'last_date_yyyymmdd', to_char(max(service_date), 'YYYYMMDD')::numeric)
FROM staging.stg_merits_services;
SELECT staging.log('stg_merits_services', 'mad_bcn_trains_2026_10_13_' || lower(operator), count(*))
FROM staging.stg_merits_services
WHERE corridor_key = 'MAD-BCN' AND service_date = '2026-10-13'
GROUP BY operator;
