-- =============================================================================
-- File:    04_analysis/q4_price_per_minute.sql
-- Question Q4: How much does a minute of travel cost by train type, i.e. is the
--          speed premium of AVE over slower products consistent?
-- Answer:  With the Promo fare an AVE minute costs about EUR 0.40, twice the
--          Alvia/Intercity figure (EUR 0.20), and with Flexible the gap is
--          about 1.5x (0.59 vs 0.38-0.41); on MAD-BCN AVE Promo is EUR 0.46/min.
-- Scope:   Kaggle 2019, all corridors, Turista class, Promo and Flexible fares
--          separately, direct trains with a duration. Median EUR/min and median
--          duration per train type; MAD-BCN shown separately.
-- Output:  view mart.v_q4_price_per_minute
-- =============================================================================

CREATE OR REPLACE VIEW mart.v_q4_price_per_minute AS
SELECT c.corridor_key, t.train_type, t.product_family, x.fare_family,
       count(*) AS n_prices,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY f.duration_min)::numeric, 0) AS median_duration_min,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY f.price_eur)::numeric, 2) AS median_price,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY f.price_eur / f.duration_min)::numeric, 3) AS median_eur_per_min
FROM mart.fact_ticket_price f
JOIN mart.dim_corridor   c USING (corridor_sk)
JOIN mart.dim_train_type t USING (train_type_sk)
JOIN mart.dim_class      k USING (class_sk)
JOIN mart.dim_fare       x USING (fare_sk)
WHERE k.seat_class = 'Turista' AND k.class_restriction = ''
  AND x.fare IN ('Promo', 'Flexible')
  AND NOT t.is_connection
  AND f.duration_min > 0
GROUP BY 1, 2, 3, 4;

-- Key figures: per train type across corridors (weighted by prices) and MAD-BCN
SELECT train_type, fare_family, sum(n_prices) AS n,
       round(sum(median_eur_per_min * n_prices) / sum(n_prices), 3) AS eur_per_min
FROM mart.v_q4_price_per_minute GROUP BY 1, 2 HAVING sum(n_prices) > 10000 ORDER BY 2, 4 DESC;
SELECT train_type, fare_family, n_prices, median_duration_min, median_price, median_eur_per_min
FROM mart.v_q4_price_per_minute WHERE corridor_key = 'MAD-BCN' ORDER BY 2, 1;
