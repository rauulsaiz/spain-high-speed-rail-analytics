-- =============================================================================
-- File:    05_reporting/04_rpt_market_quarter.sql
-- Purpose: Power BI table for market share and load factor (Q5, Q6). CNMC,
--          one row per corridor x operator (company) x quarter.
--            load_factor_pct     passenger-km / seat-km
--            market_share_pct    passengers / corridor passengers
--            entrants_present    entrants already in the corridor that quarter
--                                (an entrant counts from the quarter of its
--                                entry date, until its exit date)
--            period              'Before first entry' / 'After first entry'
--            operator_is_active_entrant  the row's own operator has entered
--          Plain view (fast).
-- Inputs:  mart.fact_corridor_quarter, mart.bridge_operator_corridor_entry, dims
-- Output:  mart.rpt_market_quarter
-- =============================================================================

CREATE OR REPLACE VIEW mart.rpt_market_quarter AS
WITH q AS (
    SELECT f.quarter_date_key, d.date AS quarter_start, d.quarter_label, d.year,
           f.corridor_sk, c.corridor_key, f.operator_sk, o.operator_code, o.operator_name,
           f.passengers, f.seats_offered, f.passenger_km, f.seat_km,
           sum(f.passengers) OVER (PARTITION BY f.corridor_sk, f.quarter_date_key) AS corridor_passengers
    FROM mart.fact_corridor_quarter f
    JOIN mart.dim_date     d ON d.date_key = f.quarter_date_key
    JOIN mart.dim_corridor c USING (corridor_sk)
    JOIN mart.dim_operator o USING (operator_sk)
),
first_entry AS (
    SELECT corridor_sk, date_trunc('quarter', min(entry_date))::date AS first_q
    FROM mart.bridge_operator_corridor_entry GROUP BY 1
)
SELECT q.quarter_date_key,
       q.quarter_start,
       q.quarter_label,
       q.year,
       q.corridor_sk,
       q.corridor_key                                            AS corridor,
       q.operator_sk,
       q.operator_code,
       q.operator_name,
       CASE WHEN q.corridor_key = 'MAD-ALC' AND q.operator_code = 'IRYO' THEN 'OTHERS'
            ELSE q.operator_code END                             AS operator_group,
       q.passengers,
       q.seats_offered,
       q.passenger_km,
       q.seat_km,
       round(100 * q.passenger_km / nullif(q.seat_km, 0), 1)     AS load_factor_pct,
       round(100 * q.passengers / nullif(q.corridor_passengers, 0), 1) AS market_share_pct,
       coalesce((SELECT string_agg(o.operator_name, ' + ' ORDER BY b.entry_date)
                 FROM mart.bridge_operator_corridor_entry b
                 JOIN mart.dim_operator o USING (operator_sk)
                 WHERE b.corridor_sk = q.corridor_sk
                   AND date_trunc('quarter', b.entry_date) <= q.quarter_start
                   AND (b.exit_date IS NULL OR b.exit_date >= q.quarter_start)),
                'None (pre-liberalisation)')                     AS entrants_present,
       CASE WHEN fe.first_q IS NULL OR q.quarter_start < fe.first_q
            THEN 'Before first entry' ELSE 'After first entry' END AS period,
       EXISTS (SELECT 1 FROM mart.bridge_operator_corridor_entry b
               JOIN mart.dim_operator o USING (operator_sk)
               WHERE b.corridor_sk = q.corridor_sk
                 AND o.company = (SELECT company FROM mart.dim_operator WHERE operator_sk = q.operator_sk)
                 AND o.operator_code <> 'RENFE_AVLO'
                 AND date_trunc('quarter', b.entry_date) <= q.quarter_start) AS operator_is_active_entrant
FROM q LEFT JOIN first_entry fe USING (corridor_sk);
