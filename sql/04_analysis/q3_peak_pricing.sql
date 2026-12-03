-- =============================================================================
-- File:    04_analysis/q3_peak_pricing.sql
-- Question Q3: Which departure time bands and weekdays are priced higher?
-- Answer:  On MAD-BCN the 09-13h band is the dearest (index 108) and the
--          17-19h band follows (105), while trains after 20h are 14 % below the
--          median; by weekday Sunday, Friday and Monday run 4-6 % above and
--          Saturday 5 % below. Excluding Semana Santa 2019 changes nothing
--          (largest move: Sunday 105.7 -> 105.8).
-- Scope:   Kaggle 2019, direct AVE, Turista Promo, MAD-BCN / MAD-SVQ / MAD-VLC.
--          Median price per time band x day of week of departure, indexed to
--          the corridor median (= 100). Fixed national holidays and Semana Santa
--          2019 (18-22 April, dim_date.is_easter) excluded.
-- Output:  view mart.v_q3_peak_pricing
-- =============================================================================

CREATE OR REPLACE VIEW mart.v_q3_peak_pricing AS
WITH base AS (
    SELECT c.corridor_key, d.iso_dow, d.day_name, f.price_eur,
           CASE WHEN f.departure_hour < 9  THEN '1 early (<09h)'
                WHEN f.departure_hour < 14 THEN '2 morning (09-13h)'
                WHEN f.departure_hour < 17 THEN '3 afternoon (14-16h)'
                WHEN f.departure_hour < 20 THEN '4 evening peak (17-19h)'
                ELSE '5 late (20h+)' END AS time_band
    FROM mart.fact_ticket_price f
    JOIN mart.dim_date       d ON d.date_key = f.departure_date_key
    JOIN mart.dim_corridor   c USING (corridor_sk)
    JOIN mart.dim_train_type t USING (train_type_sk)
    JOIN mart.dim_class      k USING (class_sk)
    JOIN mart.dim_fare       x USING (fare_sk)
    WHERE c.corridor_key IN ('MAD-BCN', 'MAD-SVQ', 'MAD-VLC')
      AND t.train_type IN ('AVE', 'AVE-TGV')
      AND k.seat_class = 'Turista' AND k.class_restriction = ''
      AND x.fare = 'Promo'
      AND NOT d.is_holiday
      AND NOT d.is_easter
),
corr AS (
    SELECT corridor_key, percentile_cont(0.5) WITHIN GROUP (ORDER BY price_eur) AS corridor_median
    FROM base GROUP BY 1
),
cell AS (
    SELECT corridor_key, time_band, iso_dow, min(day_name) AS day_name, count(*) AS n_prices,
           percentile_cont(0.5) WITHIN GROUP (ORDER BY price_eur) AS median_price
    FROM base GROUP BY 1, 2, 3
)
SELECT cell.corridor_key, time_band, iso_dow, day_name, n_prices,
       round(median_price::numeric, 2) AS median_price,
       round((100 * median_price / corridor_median)::numeric, 1) AS index_vs_corridor
FROM cell JOIN corr USING (corridor_key);

-- Key figures: time band (all days) and weekday (all bands) indices for MAD-BCN
SELECT time_band, round(sum(index_vs_corridor * n_prices) / sum(n_prices), 1) AS idx, sum(n_prices) AS n
FROM mart.v_q3_peak_pricing WHERE corridor_key = 'MAD-BCN' GROUP BY 1 ORDER BY 1;
SELECT iso_dow, min(day_name) AS day, round(sum(index_vs_corridor * n_prices) / sum(n_prices), 1) AS idx
FROM mart.v_q3_peak_pricing WHERE corridor_key = 'MAD-BCN' GROUP BY 1 ORDER BY 1;
