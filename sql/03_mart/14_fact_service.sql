-- =============================================================================
-- File:    03_mart/14_fact_service.sql
-- Purpose: Timetabled supply per source x operator x corridor x direction x
--          day of week x departure hour (MERITS for Renfe/Iryo/Ouigo, Renfe GTFS
--          as a cross-check for Renfe). Only the 5 CNMC end-to-end routes.
--
--   train_days          trains running in the cell over the source's period
--   n_days              dates with that day of week in the source x operator period
--   avg_trains_per_day  train_days / n_days
--   seats_per_train     ESTIMATE. Timetables carry no capacity, so it comes from
--                       CNMC: seat_km / train_km for the same corridor and
--                       operator, averaged over the last 4 published quarters
--                       (2025T3-2026T2). For Renfe it blends AVE, AVLO and the
--                       mix of single and double units; Iryo reports 461 on
--                       every corridor (Frecciarossa 1000). It is an average
--                       per corridor x operator, not per train.
--   est_seats_per_day   avg_trains_per_day x seats_per_train
-- Inputs:  staging.stg_merits_services, staging.stg_gtfs_services,
--          staging.stg_cnmc_operator_quarter, mart dimensions
-- Output:  mart.fact_service
-- =============================================================================

CREATE TABLE mart.fact_service (
    service_sk          serial PRIMARY KEY,
    source              text NOT NULL CHECK (source IN ('merits', 'gtfs_renfe')),
    operator_sk         int  NOT NULL REFERENCES mart.dim_operator (operator_sk),
    corridor_sk         int  NOT NULL REFERENCES mart.dim_corridor (corridor_sk),
    direction           text NOT NULL,
    iso_dow             smallint NOT NULL CHECK (iso_dow BETWEEN 1 AND 7),
    departure_hour      smallint NOT NULL CHECK (departure_hour BETWEEN 0 AND 23),
    period_start        date NOT NULL,
    period_end          date NOT NULL,
    train_days          int  NOT NULL,
    n_days              int  NOT NULL,
    avg_trains_per_day  numeric(8,3) NOT NULL,
    seats_per_train     numeric(6,1),
    est_seats_per_day   numeric(10,1),
    UNIQUE (source, operator_sk, corridor_sk, direction, iso_dow, departure_hour)
);

WITH svc AS (
    SELECT source, operator, corridor_key, direction, service_date, service_isodow, departure_hour
    FROM staging.stg_merits_services
    UNION ALL
    SELECT source, operator, corridor_key, direction, service_date, service_isodow, departure_hour
    FROM staging.stg_gtfs_services
),
period AS (            -- each source x operator covers its own date range
    SELECT source, operator, min(service_date) AS p_start, max(service_date) AS p_end
    FROM svc GROUP BY 1, 2
),
ndays AS (
    SELECT p.source, p.operator, extract(isodow FROM d)::int AS iso_dow, count(*) AS n_days
    FROM period p, generate_series(p.p_start, p.p_end, interval '1 day') d
    GROUP BY 1, 2, 3
),
seats AS (
    SELECT corridor_key, operator,
           avg(seat_km::numeric / nullif(train_km, 0)) AS seats_per_train
    FROM staging.stg_cnmc_operator_quarter
    WHERE (year, quarter) BETWEEN (2025, 3) AND (2026, 2)
    GROUP BY 1, 2
)
INSERT INTO mart.fact_service (source, operator_sk, corridor_sk, direction, iso_dow, departure_hour,
                               period_start, period_end, train_days, n_days, avg_trains_per_day,
                               seats_per_train, est_seats_per_day)
SELECT s.source, o.operator_sk, c.corridor_sk, s.direction, s.service_isodow, s.departure_hour,
       p.p_start, p.p_end,
       count(*), n.n_days,
       count(*)::numeric / n.n_days,
       round(max(se.seats_per_train), 1),
       round(count(*)::numeric / n.n_days * max(se.seats_per_train), 1)
FROM svc s
JOIN period p ON p.source = s.source AND p.operator = s.operator
JOIN ndays  n ON n.source = s.source AND n.operator = s.operator AND n.iso_dow = s.service_isodow
JOIN mart.dim_operator o ON o.operator_code = upper(s.operator)
JOIN mart.dim_corridor c ON c.corridor_key = s.corridor_key
LEFT JOIN seats se ON se.corridor_key = s.corridor_key AND se.operator = s.operator
GROUP BY s.source, o.operator_sk, c.corridor_sk, s.direction, s.service_isodow, s.departure_hour,
         p.p_start, p.p_end, n.n_days;

CREATE INDEX ON mart.fact_service (operator_sk);
CREATE INDEX ON mart.fact_service (corridor_sk);

SELECT staging.log('fact_service', 'rows', count(*)) FROM mart.fact_service;
SELECT staging.log('fact_service', 'mad_bcn_merits_seats_per_weekday_' || lower(o.operator_code),
                   round(sum(f.est_seats_per_day) / 7))
FROM mart.fact_service f
JOIN mart.dim_operator o USING (operator_sk)
JOIN mart.dim_corridor c USING (corridor_sk)
WHERE f.source = 'merits' AND c.corridor_key = 'MAD-BCN'
GROUP BY o.operator_code;
