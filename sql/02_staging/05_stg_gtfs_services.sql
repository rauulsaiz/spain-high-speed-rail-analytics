-- =============================================================================
-- File:    02_staging/05_stg_gtfs_services.sql
-- Purpose: Renfe scheduled services on the 5 CNMC end-to-end routes, one row per
--          train x origin/destination pair x service date (GTFS calendar expanded).
--          Same layout as stg_merits_services, so the two can be unioned or compared.
--          A city's stations are all stops whose name starts with the city (e.g.
--          Atocha and Chamartín for Madrid); UIC code = '0071' || 5-digit stop_id.
-- Inputs:  raw.gtfs_renfe_{stops, routes, trips, stop_times, calendar, calendar_dates}
-- Output:  staging.stg_gtfs_services
-- =============================================================================

DROP TABLE IF EXISTS staging.stg_gtfs_services;
CREATE TABLE staging.stg_gtfs_services AS
WITH stops AS (
    SELECT btrim(stop_id)                                   AS stop_id,
           '0071' || lpad(btrim(stop_id), 5, '0')          AS uic,
           btrim(stop_name)                                 AS stop_name,
           upper(translate(btrim(stop_name), 'ÀÁÉÍÓÚàáéíóú', 'AAEIOUaaeiou')) AS name_norm
    FROM raw.gtfs_renfe_stops
),
stops_city AS (
    SELECT *, CASE
                WHEN name_norm LIKE 'MADRID%'    THEN 'MADRID'
                WHEN name_norm LIKE 'BARCELONA%' THEN 'BARCELONA'
                WHEN name_norm LIKE 'SEVILLA%'   THEN 'SEVILLA'
                WHEN name_norm LIKE 'MALAGA%'    THEN 'MALAGA'
                WHEN name_norm LIKE 'VALENCIA%'  THEN 'VALENCIA'
                WHEN name_norm LIKE 'ALICANTE%'  THEN 'ALICANTE'
              END AS city
    FROM stops
),
calls AS (
    SELECT btrim(st.trip_id) AS trip_id, btrim(st.stop_sequence)::int AS seq,
           btrim(st.departure_time) AS departure_time, s.uic, s.stop_name, s.city
    FROM raw.gtfs_renfe_stop_times st
    JOIN stops_city s ON s.stop_id = btrim(st.stop_id)
    WHERE s.city IS NOT NULL
),
first_call AS (   -- first call of each trip in each city
    SELECT DISTINCT ON (trip_id, city) trip_id, city, seq, uic, stop_name, departure_time
    FROM calls
    ORDER BY trip_id, city, seq
),
od AS (           -- Madrid <-> end city pairs, oriented by stop sequence
    SELECT m.trip_id,
           CASE e.city WHEN 'BARCELONA' THEN 'MAD-BCN' WHEN 'SEVILLA' THEN 'MAD-SVQ' WHEN 'MALAGA' THEN 'MAD-AGP'
                       WHEN 'VALENCIA'  THEN 'MAD-VLC' WHEN 'ALICANTE' THEN 'MAD-ALC' END AS corridor_key,
           m.seq < e.seq                                                  AS is_outbound,
           CASE WHEN m.seq < e.seq THEN m.uic ELSE e.uic END              AS origin_uic,
           CASE WHEN m.seq < e.seq THEN m.stop_name ELSE e.stop_name END  AS origin_name,
           CASE WHEN m.seq < e.seq THEN e.uic ELSE m.uic END              AS destination_uic,
           CASE WHEN m.seq < e.seq THEN e.stop_name ELSE m.stop_name END  AS destination_name,
           CASE WHEN m.seq < e.seq THEN m.departure_time ELSE e.departure_time END AS departure_time
    FROM first_call m
    JOIN first_call e ON e.trip_id = m.trip_id AND e.city <> 'MADRID'
    WHERE m.city = 'MADRID'
),
trips AS (
    SELECT btrim(t.trip_id) AS trip_id, btrim(t.service_id) AS service_id,
           btrim(t.trip_short_name) AS train_number, btrim(r.route_short_name) AS product
    FROM raw.gtfs_renfe_trips t
    JOIN raw.gtfs_renfe_routes r ON btrim(r.route_id) = btrim(t.route_id)
),
service_dates AS (
    (
        SELECT btrim(c.service_id) AS service_id, d::date AS service_date
        FROM raw.gtfs_renfe_calendar c,
             generate_series(to_date(btrim(c.start_date), 'YYYYMMDD'),
                             to_date(btrim(c.end_date), 'YYYYMMDD'), interval '1 day') AS d
        WHERE (ARRAY[btrim(c.monday), btrim(c.tuesday), btrim(c.wednesday), btrim(c.thursday),
                     btrim(c.friday), btrim(c.saturday), btrim(c.sunday)])[extract(isodow FROM d)::int] = '1'
        UNION
        SELECT btrim(service_id), to_date(btrim(date), 'YYYYMMDD')
        FROM raw.gtfs_renfe_calendar_dates WHERE btrim(exception_type) = '1'
    )
    EXCEPT
    SELECT btrim(service_id), to_date(btrim(date), 'YYYYMMDD')
    FROM raw.gtfs_renfe_calendar_dates WHERE btrim(exception_type) = '2'
)
SELECT
    'gtfs_renfe'::text                                              AS source,
    'Renfe'::text                                                   AS operator,
    t.train_number,
    t.product,
    od.corridor_key,
    CASE WHEN od.is_outbound THEN 'outbound' ELSE 'inbound' END     AS direction,   -- outbound = from Madrid
    od.origin_uic,
    od.origin_name,
    od.destination_uic,
    od.destination_name,
    sd.service_date,
    extract(isodow FROM sd.service_date)::int                       AS service_isodow,
    od.departure_time::interval                                     AS departure_time,  -- GTFS may exceed 24:00
    split_part(od.departure_time, ':', 1)::int % 24                 AS departure_hour
FROM od
JOIN trips t          ON t.trip_id = od.trip_id
JOIN service_dates sd ON sd.service_id = t.service_id;

SELECT staging.log('stg_gtfs_services', 'rows', count(*)) FROM staging.stg_gtfs_services;
SELECT staging.log('stg_gtfs_services', 'distinct_trains', count(DISTINCT train_number)) FROM staging.stg_gtfs_services;
SELECT staging.log('stg_gtfs_services', 'mad_bcn_trains_2026_12_15', count(*))
FROM staging.stg_gtfs_services WHERE corridor_key = 'MAD-BCN' AND service_date = '2026-12-15';
