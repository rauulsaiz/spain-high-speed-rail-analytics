-- =============================================================================
-- File:    04_analysis/q7_revenue_index.sql
-- Question Q7: How do today's prices of each operator compare with Renfe's
--          2019 price on the same route, and how has revenue per
--          passenger-km moved since liberalisation?
-- Answer:  In Apr-Sep 2025 every operator on MAD-BCN priced below Renfe's 2019
--          AVE Promo (EUR 78.96 = 100): AVE 92, Iryo 76, Ouigo 65, market 81
--          (2026, 3 months: AVE 91, Iryo 79, Ouigo 67). Revenue per passenger-km
--          on MAD-BCN fell to 62 in 2023 and recovered to 75 in 2025 (73 in H1
--          2026); MAD-VLC (60) and MAD-ALC (69) lost more.
-- Method (decisions in docs/data_profile.md, "Q7" and "Decisions after the P7
--          definition"):
--   Base 2019 (Kaggle): direct AVE (AVE, AVE-TGV), Turista Promo, travel
--     1-40 days after purchase. P(c,v) = mean over trains of the per-train
--     mean price on purchase day c; P(v) = mean over available purchase days;
--     month = mean over travel days; period = mean of the monthly means.
--   CNMC: monthly basic-ticket price per brand, plus the market average
--     (mart.fact_price_month_market), labelled operator_code 'TOTAL' here.
--   Both: April-September only, both directions, VAT included (no adjustment).
--   Routes with a 2019 base: MAD-BCN, MAD-SVQ, MAD-VLC. Malaga and Alicante:
--     CNMC 2023+ evolution only, no index. Iryo on MAD-ALC is grouped as
--     'OTHERS' (marginal operator, see findings.md).
--   Revenue per passenger-km: CNMC revenue (all operators) / passenger-km (all
--     operators), per corridor and year, 2018+, 2019 = 100. Years are tagged
--     with the entrants present (mart.bridge_operator_corridor_entry).
-- Output:  views mart.v_q7_price_index, mart.v_q7_revenue_per_pkm
-- =============================================================================

CREATE OR REPLACE VIEW mart.v_q7_price_index AS
WITH k AS (
    SELECT c.corridor_key, f.departure_date_key, f.scrape_date_key, f.departure_ts, f.direction,
           avg(f.price_eur) AS p_train            -- several scrapes per train and day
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
pcv AS (SELECT corridor_key, departure_date_key, scrape_date_key, avg(p_train) AS p
        FROM k GROUP BY 1, 2, 3),
pv  AS (SELECT corridor_key, departure_date_key, avg(p) AS p FROM pcv GROUP BY 1, 2),
pm  AS (SELECT pv.corridor_key, d.month_start, avg(pv.p) AS p
        FROM pv JOIN mart.dim_date d ON d.date_key = pv.departure_date_key GROUP BY 1, 2),
base AS (SELECT corridor_key, avg(p) AS renfe_2019, count(*) AS n_months FROM pm GROUP BY 1),
cnmc AS (
    SELECT c.corridor_key, o.operator_code,
       CASE WHEN c.corridor_key = 'MAD-ALC' AND o.operator_code = 'IRYO' THEN 'OTHERS'
            ELSE o.operator_code END AS operator_group,   -- Iryo on MAD-ALC is marginal (findings.md)
           d.year,
           avg(f.avg_price_eur) AS price, count(*) AS n_months
    FROM mart.fact_price_month f
    JOIN mart.dim_date     d ON d.date_key = f.month_date_key
    JOIN mart.dim_corridor c USING (corridor_sk)
    JOIN mart.dim_operator o USING (operator_sk)
    WHERE d.month BETWEEN 4 AND 9
    GROUP BY 1, 2, 3, 4
    UNION ALL
    SELECT c.corridor_key, 'TOTAL', 'TOTAL', d.year, avg(m.avg_price_eur), count(*)
    FROM mart.fact_price_month_market m
    JOIN mart.dim_date     d ON d.date_key = m.month_date_key
    JOIN mart.dim_corridor c USING (corridor_sk)
    WHERE d.month BETWEEN 4 AND 9
    GROUP BY 1, 4
)
SELECT n.corridor_key, n.operator_code, n.operator_group, n.year, n.n_months,
       round(n.price, 2) AS avg_price_apr_sep,
       round(b.renfe_2019, 2) AS renfe_2019_apr_sep,
       round(100 * n.price / b.renfe_2019, 1) AS index_vs_renfe_2019   -- NULL for AGP / ALC
FROM cnmc n LEFT JOIN base b USING (corridor_key);

CREATE OR REPLACE VIEW mart.v_q7_revenue_per_pkm AS
WITH y AS (
    SELECT c.corridor_key, c.corridor_sk, d.year,
           count(DISTINCT d.date) AS n_quarters,
           sum(r.revenue_eur) AS revenue_eur,
           (SELECT sum(f.passenger_km) FROM mart.fact_corridor_quarter f
             JOIN mart.dim_date d2 ON d2.date_key = f.quarter_date_key
             WHERE f.corridor_sk = c.corridor_sk AND d2.year = d.year
               AND f.quarter_date_key IN (SELECT quarter_date_key FROM mart.fact_corridor_revenue_quarter r2
                                          WHERE r2.corridor_sk = c.corridor_sk)) AS passenger_km
    FROM mart.fact_corridor_revenue_quarter r
    JOIN mart.dim_date     d ON d.date_key = r.quarter_date_key
    JOIN mart.dim_corridor c USING (corridor_sk)
    WHERE c.corridor_key <> 'RESTO'
    GROUP BY 1, 2, 3
)
SELECT y.corridor_key, y.year, y.n_quarters,
       round(y.revenue_eur / y.passenger_km, 4) AS revenue_per_pkm,
       round(100 * (y.revenue_eur / y.passenger_km)
             / max(y.revenue_eur / y.passenger_km) FILTER (WHERE y.year = 2019) OVER (PARTITION BY y.corridor_key), 1) AS index_2019_100,
       coalesce((SELECT string_agg(o.operator_name, ' + ' ORDER BY b.entry_date)
                 FROM mart.bridge_operator_corridor_entry b JOIN mart.dim_operator o USING (operator_sk)
                 WHERE b.corridor_sk = y.corridor_sk AND b.entry_date <= make_date(y.year, 12, 31)
                   AND (b.exit_date IS NULL OR b.exit_date >= make_date(y.year, 1, 1))),
                'pre_liberalisation') AS entrants_present
FROM y;

-- Key figures 1: price index vs Renfe 2019 (Apr-Sep), routes with a base
SELECT corridor_key, renfe_2019_apr_sep AS base, year, max(n_months) AS months,
       max(index_vs_renfe_2019) FILTER (WHERE operator_code = 'RENFE_AVE')  AS ave,
       max(index_vs_renfe_2019) FILTER (WHERE operator_code = 'RENFE_AVLO') AS avlo,
       max(index_vs_renfe_2019) FILTER (WHERE operator_code = 'IRYO')       AS iryo,
       max(index_vs_renfe_2019) FILTER (WHERE operator_code = 'OUIGO')      AS ouigo,
       max(index_vs_renfe_2019) FILTER (WHERE operator_code = 'TOTAL')      AS total
FROM mart.v_q7_price_index WHERE renfe_2019_apr_sep IS NOT NULL
GROUP BY 1, 2, 3 ORDER BY 1, 3;

-- Key figures 2: Malaga / Alicante prices (EUR, no index)
SELECT corridor_key, year, max(n_months) AS months,
       max(avg_price_apr_sep) FILTER (WHERE operator_code = 'RENFE_AVE')  AS ave,
       max(avg_price_apr_sep) FILTER (WHERE operator_code = 'RENFE_AVLO') AS avlo,
       max(avg_price_apr_sep) FILTER (WHERE operator_group = 'IRYO')      AS iryo,
       max(avg_price_apr_sep) FILTER (WHERE operator_group = 'OTHERS')    AS others,
       max(avg_price_apr_sep) FILTER (WHERE operator_code = 'OUIGO')      AS ouigo,
       max(avg_price_apr_sep) FILTER (WHERE operator_code = 'TOTAL')      AS total
FROM mart.v_q7_price_index WHERE renfe_2019_apr_sep IS NULL
GROUP BY 1, 2 ORDER BY 1, 2;

-- Key figures 3: revenue per passenger-km index (2019 = 100)
SELECT corridor_key, year, n_quarters, revenue_per_pkm, index_2019_100, entrants_present
FROM mart.v_q7_revenue_per_pkm ORDER BY 1, 2;
