-- =============================================================================
-- File:    05_reporting/03_rpt_supply_by_hour.sql
-- Purpose: Power BI table for seat supply by time band (Q8). MERITS timetables
--          (Aug-Dec 2026), both directions, average day of the week.
--          One row per corridor x operator x time band.
--            seats_per_day   estimated: trains x seats per train (CNMC
--                            seat-km / train-km, see fact_service)
--            pct_of_band_seats  operator's share of the band's seats
--          Plain view (fast).
-- Inputs:  mart.fact_service and dimensions
-- Output:  mart.rpt_supply_by_hour
-- =============================================================================

CREATE OR REPLACE VIEW mart.rpt_supply_by_hour AS
WITH s AS (
    SELECT f.corridor_sk, c.corridor_key, f.operator_sk, o.operator_code, o.operator_name,
           CASE WHEN f.departure_hour < 9  THEN 1 WHEN f.departure_hour < 14 THEN 2
                WHEN f.departure_hour < 17 THEN 3 WHEN f.departure_hour < 20 THEN 4
                ELSE 5 END AS band,
           f.avg_trains_per_day, f.est_seats_per_day
    FROM mart.fact_service f
    JOIN mart.dim_corridor c USING (corridor_sk)
    JOIN mart.dim_operator o USING (operator_sk)
    WHERE f.source = 'merits'
)
SELECT corridor_sk,
       corridor_key                                                       AS corridor,
       operator_sk,
       operator_code,
       operator_name,
       CASE WHEN corridor_key = 'MAD-ALC' AND operator_code = 'IRYO' THEN 'OTHERS'
            ELSE operator_code END                                        AS operator_group,
       band                                                               AS time_band_sort,
       (ARRAY['Early (<09h)','Morning (09-13h)','Afternoon (14-16h)',
              'Evening peak (17-19h)','Late (20h+)'])[band]               AS time_band,
       round(sum(avg_trains_per_day) / 7, 1)                              AS trains_per_day,
       round(sum(est_seats_per_day) / 7)                                  AS seats_per_day,
       round(100 * sum(est_seats_per_day)
             / sum(sum(est_seats_per_day)) OVER (PARTITION BY corridor_sk, band), 1) AS pct_of_band_seats
FROM s
GROUP BY corridor_sk, corridor_key, operator_sk, operator_code, operator_name, band;
