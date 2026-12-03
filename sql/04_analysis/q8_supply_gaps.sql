-- =============================================================================
-- File:    04_analysis/q8_supply_gaps.sql
-- Question Q8: How is each operator's seat supply spread over the day, and
--          where does Renfe face the most competing seats?
-- Answer:  On MAD-BCN Renfe offers 54 % of daily seats; its share peaks in
--          the 14-16h (64 %) and 17-19h (59 %) bands and falls to 29 % after
--          20h, where Ouigo holds 56 % of seats. Ouigo's double-deck trains
--          give it 16 % of seats from 12 % of trains.
-- Method:  MERITS timetables (Aug-Dec 2026), weighted by estimated seats per
--          train (CNMC seat-km / train-km, see fact_service). Seats per average
--          day per corridor x operator x time band (same bands as Q3), both
--          directions. Renfe GTFS is not added (it would double count Renfe).
-- Output:  view mart.v_q8_supply_by_band
-- =============================================================================

CREATE OR REPLACE VIEW mart.v_q8_supply_by_band AS
WITH s AS (
    SELECT c.corridor_key, o.operator_code, f.iso_dow,
           CASE WHEN f.departure_hour < 9  THEN '1 early (<09h)'
                WHEN f.departure_hour < 14 THEN '2 morning (09-13h)'
                WHEN f.departure_hour < 17 THEN '3 afternoon (14-16h)'
                WHEN f.departure_hour < 20 THEN '4 evening peak (17-19h)'
                ELSE '5 late (20h+)' END AS time_band,
           f.avg_trains_per_day, f.est_seats_per_day
    FROM mart.fact_service f
    JOIN mart.dim_corridor c USING (corridor_sk)
    JOIN mart.dim_operator o USING (operator_sk)
    WHERE f.source = 'merits'
)
SELECT corridor_key, operator_code, time_band,
       round(sum(avg_trains_per_day) / 7, 1) AS trains_per_day,
       round(sum(est_seats_per_day) / 7)     AS seats_per_day,
       round(100 * sum(est_seats_per_day) / sum(sum(est_seats_per_day))
             OVER (PARTITION BY corridor_key, time_band), 1) AS seat_share_in_band_pct
FROM s GROUP BY 1, 2, 3;

-- Key figures 1: MAD-BCN seats per day and Renfe share by band
SELECT time_band,
       sum(seats_per_day) AS all_seats,
       max(seat_share_in_band_pct) FILTER (WHERE operator_code = 'RENFE') AS renfe_pct,
       max(seat_share_in_band_pct) FILTER (WHERE operator_code = 'IRYO')  AS iryo_pct,
       max(seat_share_in_band_pct) FILTER (WHERE operator_code = 'OUIGO') AS ouigo_pct
FROM mart.v_q8_supply_by_band WHERE corridor_key = 'MAD-BCN'
GROUP BY 1 ORDER BY 1;

-- Key figures 2: seat share vs train share per corridor and operator (whole day)
SELECT corridor_key, operator_code,
       round(100 * sum(trains_per_day) / sum(sum(trains_per_day)) OVER (PARTITION BY corridor_key), 1) AS train_share,
       round(100 * sum(seats_per_day)  / sum(sum(seats_per_day))  OVER (PARTITION BY corridor_key), 1) AS seat_share
FROM mart.v_q8_supply_by_band GROUP BY 1, 2 ORDER BY 1, 2;
