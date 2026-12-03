-- =============================================================================
-- File:    04_analysis/q1_booking_curve.sql
-- Question Q1: How does the Renfe price change as departure gets closer
--          (booking curve, up to 60 days ahead)?
-- Answer:  Renfe did yield management in 2019 by closing fares, not by moving
--          the Promo price: on MAD-BCN the share of trains with no Promo left
--          rises from 31 % (31-60 days) to 76 % (0-1 days), so the cheapest
--          offer climbs from EUR 85 to EUR 108 (+27 %) while the Promo price
--          itself stays flat; SVQ (21 -> 80 %) and VLC (8 -> 57 %) behave the same.
-- Scope:   Kaggle Apr-Dec 2019, direct AVE trains (AVE, AVE-TGV), Turista,
--          Promo fare (the base fare), MAD-BCN / MAD-SVQ / MAD-VLC.
--          (a) median Promo price per days-ahead bucket, index vs 31-60 days;
--          (b) per train x scrape day: cheapest offer (any class/fare) and
--              whether Turista Promo was offered, per bucket (see below).
-- Output:  views mart.v_q1_booking_curve, mart.v_q1_fare_closing
-- =============================================================================

CREATE OR REPLACE VIEW mart.v_q1_booking_curve AS
WITH base AS (
    SELECT c.corridor_key, f.days_ahead_calendar AS d, f.price_eur
    FROM mart.fact_ticket_price f
    JOIN mart.dim_corridor   c USING (corridor_sk)
    JOIN mart.dim_train_type t USING (train_type_sk)
    JOIN mart.dim_class      k USING (class_sk)
    JOIN mart.dim_fare       x USING (fare_sk)
    WHERE c.corridor_key IN ('MAD-BCN', 'MAD-SVQ', 'MAD-VLC')
      AND t.train_type IN ('AVE', 'AVE-TGV')
      AND k.seat_class = 'Turista' AND k.class_restriction = ''
      AND x.fare = 'Promo'
),
bucketed AS (
    SELECT corridor_key, price_eur,
           CASE WHEN d <= 1  THEN 1 WHEN d <= 3  THEN 2 WHEN d <= 7  THEN 3
                WHEN d <= 14 THEN 4 WHEN d <= 21 THEN 5 WHEN d <= 30 THEN 6
                ELSE 7 END AS bucket_order
    FROM base
),
agg AS (
    SELECT corridor_key, bucket_order,
           count(*) AS n_prices,
           percentile_cont(0.5) WITHIN GROUP (ORDER BY price_eur) AS median_price,
           avg(price_eur) AS avg_price
    FROM bucketed GROUP BY 1, 2
)
SELECT corridor_key, bucket_order,
       (ARRAY['0-1','2-3','4-7','8-14','15-21','22-30','31-60'])[bucket_order] AS days_ahead_bucket,
       n_prices,
       round(median_price::numeric, 2) AS median_price,
       round(avg_price, 2) AS avg_price,
       round((100 * median_price / first_value(median_price) OVER
             (PARTITION BY corridor_key ORDER BY bucket_order DESC))::numeric, 1) AS index_vs_31_60
FROM agg;

SELECT corridor_key, days_ahead_bucket, n_prices, median_price, avg_price, index_vs_31_60
FROM mart.v_q1_booking_curve ORDER BY corridor_key, bucket_order;

-- -----------------------------------------------------------------------------
-- Q1 (b): yield through fare closing. Per train x scrape day (direct AVE, any
-- class/fare): cheapest price offered that day, and whether a Turista Promo was
-- offered at all. Median of the cheapest offer and % of train-days without
-- Promo, per days-ahead bucket.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW mart.v_q1_fare_closing AS
WITH td AS (
    SELECT c.corridor_key, f.direction, f.departure_ts, f.scrape_date_key,
           min(f.days_ahead_calendar) AS d,
           min(f.price_eur) AS min_price,
           bool_or(k.seat_class = 'Turista' AND k.class_restriction = '' AND x.fare = 'Promo') AS has_promo
    FROM mart.fact_ticket_price f
    JOIN mart.dim_corridor   c USING (corridor_sk)
    JOIN mart.dim_train_type t USING (train_type_sk)
    JOIN mart.dim_class      k USING (class_sk)
    JOIN mart.dim_fare       x USING (fare_sk)
    WHERE c.corridor_key IN ('MAD-BCN', 'MAD-SVQ', 'MAD-VLC')
      AND t.train_type IN ('AVE', 'AVE-TGV')
    GROUP BY 1, 2, 3, 4
),
b AS (
    SELECT *, CASE WHEN d <= 1  THEN 1 WHEN d <= 3  THEN 2 WHEN d <= 7  THEN 3
                   WHEN d <= 14 THEN 4 WHEN d <= 21 THEN 5 WHEN d <= 30 THEN 6
                   ELSE 7 END AS bucket_order
    FROM td
)
SELECT corridor_key, bucket_order,
       (ARRAY['0-1','2-3','4-7','8-14','15-21','22-30','31-60'])[bucket_order] AS days_ahead_bucket,
       count(*) AS train_days,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY min_price)::numeric, 2) AS median_min_price,
       round(100.0 * avg((NOT has_promo)::int), 1) AS pct_without_promo
FROM b GROUP BY 1, 2;

SELECT corridor_key, days_ahead_bucket, train_days, median_min_price, pct_without_promo
FROM mart.v_q1_fare_closing ORDER BY corridor_key, bucket_order;
