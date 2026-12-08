-- =============================================================================
-- File:    05_reporting/01_rpt_booking_curve.sql
-- Purpose: Power BI table for the booking curve (Q1). Renfe 2019 (Kaggle),
--          direct AVE trains (AVE, AVE-TGV), MAD-BCN / MAD-SVQ / MAD-VLC.
--          One row per corridor x days-ahead bucket.
--            median_promo_price_eur     Turista Promo offers (as Q1 a)
--            median_cheapest_offer_eur  cheapest offer of any class/fare per
--                                       train x scrape day (as Q1 b)
--            pct_trains_without_promo   % of train x scrape days with no
--                                       Turista Promo on offer (as Q1 b)
--          MATERIALIZED as mart.mv_booking_curve: it scans the 7.5 M-row price
--          fact (> 5 s as a view). mart.rpt_booking_curve is a plain view on
--          it, because the Power BI PostgreSQL connector does not list
--          materialized views. After rebuilding the mart, re-run this file
--          (or REFRESH MATERIALIZED VIEW mart.mv_booking_curve).
-- Inputs:  mart.fact_ticket_price and dimensions
-- Output:  mart.mv_booking_curve (materialized), mart.rpt_booking_curve (view)
-- =============================================================================

DROP VIEW IF EXISTS mart.rpt_booking_curve;
DROP MATERIALIZED VIEW IF EXISTS mart.rpt_booking_curve;
DROP MATERIALIZED VIEW IF EXISTS mart.mv_booking_curve;
CREATE MATERIALIZED VIEW mart.mv_booking_curve AS
WITH obs AS (
    SELECT c.corridor_sk, c.corridor_key, f.direction, f.departure_ts, f.scrape_date_key,
           f.days_ahead_calendar AS d, f.price_eur,
           (k.seat_class = 'Turista' AND k.class_restriction = '' AND x.fare = 'Promo') AS is_promo
    FROM mart.fact_ticket_price f
    JOIN mart.dim_corridor   c USING (corridor_sk)
    JOIN mart.dim_train_type t USING (train_type_sk)
    JOIN mart.dim_class      k USING (class_sk)
    JOIN mart.dim_fare       x USING (fare_sk)
    WHERE c.corridor_key IN ('MAD-BCN', 'MAD-SVQ', 'MAD-VLC')
      AND t.train_type IN ('AVE', 'AVE-TGV')
),
bucket AS (
    SELECT o.*,
           CASE WHEN d <= 1 THEN 1 WHEN d <= 3 THEN 2 WHEN d <= 7 THEN 3
                WHEN d <= 14 THEN 4 WHEN d <= 30 THEN 5 ELSE 6 END AS b
    FROM obs o
),
train_day AS (
    SELECT corridor_sk, corridor_key, direction, departure_ts, scrape_date_key,
           min(d) AS d, min(price_eur) AS cheapest, bool_or(is_promo) AS has_promo
    FROM obs GROUP BY 1, 2, 3, 4, 5
),
td_bucket AS (
    SELECT corridor_sk, corridor_key, cheapest, has_promo,
           CASE WHEN d <= 1 THEN 1 WHEN d <= 3 THEN 2 WHEN d <= 7 THEN 3
                WHEN d <= 14 THEN 4 WHEN d <= 30 THEN 5 ELSE 6 END AS b
    FROM train_day
),
promo AS (
    SELECT corridor_sk, b, count(*) AS n,
           percentile_cont(0.5) WITHIN GROUP (ORDER BY price_eur) AS med
    FROM bucket WHERE is_promo GROUP BY 1, 2
),
td AS (
    SELECT corridor_sk, corridor_key, b, count(*) AS n,
           percentile_cont(0.5) WITHIN GROUP (ORDER BY cheapest) AS med_cheapest,
           avg((NOT has_promo)::int) AS share_no_promo
    FROM td_bucket GROUP BY 1, 2, 3
)
SELECT td.corridor_sk,
       td.corridor_key                                                     AS corridor,
       td.b                                                                AS bucket_sort,
       (ARRAY['0-1','2-3','4-7','8-14','15-30','31-60'])[td.b]             AS days_ahead_bucket,
       round(p.med::numeric, 2)                                            AS median_promo_price_eur,
       round(td.med_cheapest::numeric, 2)                                  AS median_cheapest_offer_eur,
       round(100 * td.share_no_promo, 1)                                   AS pct_trains_without_promo,
       p.n                                                                 AS promo_price_observations,
       td.n                                                                AS train_day_observations
FROM td JOIN promo p USING (corridor_sk, b);

CREATE VIEW mart.rpt_booking_curve AS SELECT * FROM mart.mv_booking_curve;
