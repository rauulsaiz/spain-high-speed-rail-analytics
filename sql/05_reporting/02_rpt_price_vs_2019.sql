-- =============================================================================
-- File:    05_reporting/02_rpt_price_vs_2019.sql
-- Purpose: Power BI table for prices vs Renfe 2019 (Q7). One row per CNMC route
--          x operator brand x year, April-September only, VAT included.
--            renfe_2019_base_eur  Renfe AVE Turista Promo 2019 with the CNMC
--                                 method (see q7_revenue_index.sql); only for
--                                 MAD-BCN / MAD-SVQ / MAD-VLC
--            price_index_2019_100 avg_price_eur / base x 100 (NULL for Malaga
--                                 and Alicante: no 2019 base)
--            operator_group       Iryo on MAD-ALC = 'OTHERS' (marginal)
--            market_avg_price_eur, market_index_2019_100
--                                 CNMC all-operator average for the same
--                                 route x year (fact_price_month_market);
--                                 repeated on each operator row, not a row
--          MATERIALIZED as mart.mv_price_vs_2019 (the 2019 base scans the price
--          fact, > 5 s as a view). mart.rpt_price_vs_2019 is a plain view on
--          it, because the Power BI PostgreSQL connector does not list
--          materialized views. After rebuilding the mart, re-run this file
--          (or REFRESH MATERIALIZED VIEW mart.mv_price_vs_2019).
-- Inputs:  mart.fact_ticket_price, mart.fact_price_month,
--          mart.fact_price_month_market and dimensions
-- Output:  mart.mv_price_vs_2019 (materialized), mart.rpt_price_vs_2019 (view)
-- =============================================================================

DROP VIEW IF EXISTS mart.rpt_price_vs_2019;
DROP MATERIALIZED VIEW IF EXISTS mart.rpt_price_vs_2019;
DROP MATERIALIZED VIEW IF EXISTS mart.mv_price_vs_2019;
CREATE MATERIALIZED VIEW mart.mv_price_vs_2019 AS
WITH k AS (
    SELECT c.corridor_key, f.departure_date_key, f.scrape_date_key, f.departure_ts, f.direction,
           avg(f.price_eur) AS p_train
    FROM mart.fact_ticket_price f
    JOIN mart.dim_corridor   c USING (corridor_sk)
    JOIN mart.dim_train_type t USING (train_type_sk)
    JOIN mart.dim_class      cl USING (class_sk)
    JOIN mart.dim_fare       x USING (fare_sk)
    JOIN mart.dim_date       d ON d.date_key = f.departure_date_key
    WHERE c.corridor_key IN ('MAD-BCN', 'MAD-SVQ', 'MAD-VLC')
      AND t.train_type IN ('AVE', 'AVE-TGV')
      AND cl.seat_class = 'Turista' AND cl.class_restriction = ''
      AND x.fare = 'Promo'
      AND f.days_ahead_calendar BETWEEN 1 AND 40
      AND d.month BETWEEN 4 AND 9
    GROUP BY 1, 2, 3, 4, 5
),
pcv AS (SELECT corridor_key, departure_date_key, scrape_date_key, avg(p_train) AS p FROM k GROUP BY 1, 2, 3),
pv  AS (SELECT corridor_key, departure_date_key, avg(p) AS p FROM pcv GROUP BY 1, 2),
pm  AS (SELECT pv.corridor_key, d.month_start, avg(pv.p) AS p
        FROM pv JOIN mart.dim_date d ON d.date_key = pv.departure_date_key GROUP BY 1, 2),
base AS (SELECT corridor_key, avg(p) AS renfe_2019 FROM pm GROUP BY 1),
cnmc AS (
    SELECT c.corridor_sk, c.corridor_key, c.cnmc_trayecto, o.operator_sk, o.operator_code, o.operator_name,
           d.year, avg(f.avg_price_eur) AS price, count(*) AS n_months
    FROM mart.fact_price_month f
    JOIN mart.dim_date     d ON d.date_key = f.month_date_key
    JOIN mart.dim_corridor c USING (corridor_sk)
    JOIN mart.dim_operator o USING (operator_sk)
    WHERE d.month BETWEEN 4 AND 9
    GROUP BY 1, 2, 3, 4, 5, 6, 7
),
mkt AS (
    SELECT m.corridor_sk, d.year, avg(m.avg_price_eur) AS price
    FROM mart.fact_price_month_market m
    JOIN mart.dim_date d ON d.date_key = m.month_date_key
    WHERE d.month BETWEEN 4 AND 9
    GROUP BY 1, 2
)
SELECT n.corridor_sk,
       n.corridor_key                                       AS corridor,
       n.cnmc_trayecto                                      AS route_name,
       n.operator_sk,
       n.operator_code,
       n.operator_name,
       CASE WHEN n.corridor_key = 'MAD-ALC' AND n.operator_code = 'IRYO' THEN 'OTHERS'
            ELSE n.operator_code END                        AS operator_group,
       n.year,
       n.n_months                                           AS months_covered,
       round(n.price, 2)                                    AS avg_price_eur,
       round(b.renfe_2019, 2)                               AS renfe_2019_base_eur,
       round(100 * n.price / b.renfe_2019, 1)               AS price_index_2019_100,
       round(m.price, 2)                                    AS market_avg_price_eur,
       round(100 * m.price / b.renfe_2019, 1)               AS market_index_2019_100
FROM cnmc n
LEFT JOIN base b USING (corridor_key)
LEFT JOIN mkt  m USING (corridor_sk, year);

CREATE VIEW mart.rpt_price_vs_2019 AS SELECT * FROM mart.mv_price_vs_2019;
