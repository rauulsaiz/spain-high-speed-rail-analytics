-- =============================================================================
-- File:    04_analysis/q6_load_factor.sql
-- Question Q6: How full are each operator's trains (load factor) per corridor?
-- Answer:  Renfe keeps its trains as full as before on MAD-BCN (79 % vs 78 %
--          in 2019), but Ouigo fills 88 % and Iryo 69 %; Renfe's load factor
--          only fell where its volume grew with competition (MAD-VLC 77.5 ->
--          70.6 %, MAD-ALC 76.6 -> 67.5 %).
-- Method:  CNMC load factor = passenger-km / seat-km per corridor x operator x
--          quarter. Key figures: last 4 quarters and 2019.
-- Output:  view mart.v_q6_load_factor
-- =============================================================================

CREATE OR REPLACE VIEW mart.v_q6_load_factor AS
SELECT c.corridor_key, d.date AS quarter_start, d.quarter_label, o.operator_code,
       f.passenger_km, f.seat_km,
       round(100 * f.passenger_km / nullif(f.seat_km, 0), 1) AS load_factor_pct,
       round(f.seat_km / nullif(f.train_km, 0)) AS seats_per_train
FROM mart.fact_corridor_quarter f
JOIN mart.dim_date     d ON d.date_key = f.quarter_date_key
JOIN mart.dim_corridor c USING (corridor_sk)
JOIN mart.dim_operator o USING (operator_sk);

SELECT corridor_key, operator_code,
       round(100 * sum(passenger_km) FILTER (WHERE extract(year FROM quarter_start) = 2019)
                 / sum(seat_km)      FILTER (WHERE extract(year FROM quarter_start) = 2019), 1) AS lf_2019,
       round(100 * sum(passenger_km) FILTER (WHERE quarter_start > (SELECT max(quarter_start) FROM mart.v_q6_load_factor) - interval '1 year')
                 / sum(seat_km)      FILTER (WHERE quarter_start > (SELECT max(quarter_start) FROM mart.v_q6_load_factor) - interval '1 year'), 1) AS lf_last4q
FROM mart.v_q6_load_factor
GROUP BY 1, 2 ORDER BY 1, 2;
