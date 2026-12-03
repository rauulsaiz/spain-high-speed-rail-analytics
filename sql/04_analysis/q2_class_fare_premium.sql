-- =============================================================================
-- File:    04_analysis/q2_class_fare_premium.sql
-- Question Q2: How much more does Renfe charge for a better class and for a
--          flexible fare?
-- Answer:  On the same train and scrape day, Preferente costs a median 15 %
--          more than Turista (EUR 6-13), and Flexible 27 % more than Promo
--          (EUR 15-23); both ratios are almost identical on BCN, SVQ and VLC.
-- Method:  Paired comparison: same train (corridor, direction, departure_ts,
--          train type) seen on the same scrape day. Each Kaggle row is one
--          class/fare offer seen at its own instant (no two offers share an
--          insert_ts), so pairing is by scrape day, using the minimum price of
--          each class/fare cell that day. Lead time and demand are held
--          (almost) constant. Ratios:
--            class premium = Preferente / Turista, both Promo
--            fare premium  = Flexible / Promo, both Turista
--          Direct AVE trains, MAD-BCN / MAD-SVQ / MAD-VLC, Kaggle 2019.
-- Output:  view mart.v_q2_premium_pairs
-- =============================================================================

CREATE OR REPLACE VIEW mart.v_q2_premium_pairs AS
WITH base AS (
    SELECT c.corridor_key, f.direction, f.departure_ts, f.scrape_date_key, f.train_type_sk,
           k.seat_class, x.fare, f.price_eur
    FROM mart.fact_ticket_price f
    JOIN mart.dim_corridor   c USING (corridor_sk)
    JOIN mart.dim_train_type t USING (train_type_sk)
    JOIN mart.dim_class      k USING (class_sk)
    JOIN mart.dim_fare       x USING (fare_sk)
    WHERE c.corridor_key IN ('MAD-BCN', 'MAD-SVQ', 'MAD-VLC')
      AND t.train_type IN ('AVE', 'AVE-TGV')
      AND k.class_restriction = ''
      AND k.seat_class IN ('Turista', 'Preferente')
      AND x.fare IN ('Promo', 'Flexible')
),
per_obs AS (       -- one row per train x scrape day, min price per class/fare cell
    SELECT corridor_key, direction, departure_ts, scrape_date_key, train_type_sk,
           min(price_eur) FILTER (WHERE seat_class = 'Turista'    AND fare = 'Promo')    AS tur_promo,
           min(price_eur) FILTER (WHERE seat_class = 'Preferente' AND fare = 'Promo')    AS pref_promo,
           min(price_eur) FILTER (WHERE seat_class = 'Turista'    AND fare = 'Flexible') AS tur_flex
    FROM base
    GROUP BY 1, 2, 3, 4, 5
)
SELECT corridor_key, 'class: Preferente / Turista (Promo)' AS premium,
       pref_promo / tur_promo AS ratio, pref_promo - tur_promo AS diff_eur
FROM per_obs WHERE pref_promo IS NOT NULL AND tur_promo IS NOT NULL
UNION ALL
SELECT corridor_key, 'fare: Flexible / Promo (Turista)',
       tur_flex / tur_promo, tur_flex - tur_promo
FROM per_obs WHERE tur_flex IS NOT NULL AND tur_promo IS NOT NULL;

SELECT corridor_key, premium, count(*) AS pairs,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY ratio)::numeric, 3)    AS median_ratio,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY diff_eur)::numeric, 2) AS median_diff_eur
FROM mart.v_q2_premium_pairs
GROUP BY ROLLUP (premium, corridor_key)
HAVING premium IS NOT NULL
ORDER BY premium, corridor_key NULLS LAST;
