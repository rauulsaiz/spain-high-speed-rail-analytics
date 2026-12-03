-- =============================================================================
-- File:    04_analysis/q5_market_share.sql
-- Question Q5: How has Renfe's market share on the 5 liberalised corridors
--          changed since each competitor entered?
-- Answer:  On MAD-BCN Renfe went from 100 % of passengers to about 60 % (last 4
--          quarters: Iryo 23.5 %, Ouigo 16.8 %) and has held 58-60 % since Iryo
--          entered in 2023; Renfe still carries 3 % fewer passengers than in
--          2019 while the market grew 62 %. Renfe's share is 52-68 % on the
--          other four corridors (lowest on MAD-VLC).
-- Method:  CNMC passengers per corridor x operator (company level) x quarter.
--          Each quarter is tagged with the entrants already present (from
--          mart.bridge_operator_corridor_entry): an entrant counts from the
--          quarter of its entry date; 'pre_liberalisation' = before the first one.
--          operator_group: Iryo on MAD-ALC is shown as 'OTHERS' (4 % of
--          passengers); it stays in totals and shares.
-- Output:  view mart.v_q5_market_share
-- =============================================================================

CREATE OR REPLACE VIEW mart.v_q5_market_share AS
WITH q AS (
    SELECT c.corridor_key, c.corridor_sk, d.date AS quarter_start, d.quarter_label,
           o.operator_code,
       CASE WHEN c.corridor_key = 'MAD-ALC' AND o.operator_code = 'IRYO' THEN 'OTHERS'
            ELSE o.operator_code END AS operator_group,   -- Iryo on MAD-ALC is marginal (findings.md)
           f.passengers, f.passenger_km,
           sum(f.passengers) OVER (PARTITION BY c.corridor_key, d.date) AS corridor_passengers
    FROM mart.fact_corridor_quarter f
    JOIN mart.dim_date     d ON d.date_key = f.quarter_date_key
    JOIN mart.dim_corridor c USING (corridor_sk)
    JOIN mart.dim_operator o USING (operator_sk)
),
phase AS (
    SELECT DISTINCT q.corridor_key, q.quarter_start,
           coalesce((SELECT string_agg(o.operator_name, ' + ' ORDER BY b.entry_date)
                     FROM mart.bridge_operator_corridor_entry b
                     JOIN mart.dim_operator o USING (operator_sk)
                     WHERE b.corridor_sk = q.corridor_sk
                       AND date_trunc('quarter', b.entry_date) <= q.quarter_start
                       AND (b.exit_date IS NULL OR b.exit_date >= q.quarter_start)),
                    'pre_liberalisation') AS entrants_present
    FROM q
)
SELECT q.corridor_key, q.quarter_start, q.quarter_label, q.operator_code, q.operator_group,
       p.entrants_present,
       q.passengers, q.corridor_passengers,
       round(100 * q.passengers / nullif(q.corridor_passengers, 0), 1) AS share_pct
FROM q JOIN phase p USING (corridor_key, quarter_start);

-- Key figures 1: Renfe share, last full pre-entry year vs last 4 quarters
WITH first_entry AS (
    SELECT c.corridor_key, date_trunc('quarter', min(b.entry_date))::date AS first_q
    FROM mart.bridge_operator_corridor_entry b JOIN mart.dim_corridor c USING (corridor_sk)
    GROUP BY 1
),
last_q AS (SELECT max(quarter_start) AS lq FROM mart.v_q5_market_share)
SELECT v.corridor_key,
       round(100 * sum(v.passengers) FILTER (WHERE v.operator_code = 'RENFE' AND v.quarter_start BETWEEN '2019-01-01' AND '2019-10-01')
             / sum(v.passengers) FILTER (WHERE v.quarter_start BETWEEN '2019-01-01' AND '2019-10-01'), 1) AS renfe_share_2019,
       round(100 * sum(v.passengers) FILTER (WHERE v.operator_code = 'RENFE' AND v.quarter_start > l.lq - interval '1 year')
             / sum(v.passengers) FILTER (WHERE v.quarter_start > l.lq - interval '1 year'), 1) AS renfe_share_last4q,
       round(sum(v.passengers) FILTER (WHERE v.quarter_start > l.lq - interval '1 year')
             / sum(v.passengers) FILTER (WHERE v.quarter_start BETWEEN '2019-01-01' AND '2019-10-01') * 100 - 100, 0) AS market_growth_pct,
       round(sum(v.passengers) FILTER (WHERE v.operator_code = 'RENFE' AND v.quarter_start > l.lq - interval '1 year')
             / sum(v.passengers) FILTER (WHERE v.operator_code = 'RENFE' AND v.quarter_start BETWEEN '2019-01-01' AND '2019-10-01') * 100 - 100, 0) AS renfe_volume_change_pct,
       min(f.first_q) AS first_entry_q
FROM mart.v_q5_market_share v CROSS JOIN last_q l JOIN first_entry f USING (corridor_key)
GROUP BY v.corridor_key ORDER BY 1;

-- Key figures 2: share by operator group in the last 4 quarters (MAD-BCN, MAD-ALC)
SELECT corridor_key, operator_group, round(100 * sum(passengers) / sum(sum(passengers)) OVER (PARTITION BY corridor_key), 1) AS share_pct
FROM mart.v_q5_market_share
WHERE corridor_key IN ('MAD-BCN', 'MAD-ALC')
  AND quarter_start > (SELECT max(quarter_start) FROM mart.v_q5_market_share) - interval '1 year'
GROUP BY 1, 2 ORDER BY 1, 3 DESC;

-- Key figures 3: MAD-BCN Renfe share per year and phase
SELECT extract(year FROM quarter_start) AS year, min(entrants_present) AS entrants,
       round(100 * sum(passengers) FILTER (WHERE operator_code = 'RENFE') / sum(passengers), 1) AS renfe_share
FROM mart.v_q5_market_share WHERE corridor_key = 'MAD-BCN'
GROUP BY 1 ORDER BY 1;
