-- =============================================================================
-- File:    tests/data_quality_checks.sql
-- Purpose: Data quality checks on the mart. Each check logs the number of
--          offending rows (staging.log); the file raises an error at the end
--          if any check is not 0, so `python scripts/run_sql.py sql/tests`
--          fails loudly.
--          1. Referential integrity: no fact row without its dimension row.
--          2. Row counts: staging -> mart reconcile.
--          3. Ranges: prices > 0, days_ahead 0-60, plausible measures.
-- Inputs:  mart.*, staging.*
-- Output:  rows in staging.etl_log (step = 'test'), error if a check fails
-- =============================================================================

CREATE TEMP TABLE test_result (check_name text, bad bigint) ON COMMIT DROP;

-- 1. Referential integrity (anti-joins; FKs enforce it too, this proves it) ---
INSERT INTO test_result
SELECT 'ri_ticket_price_dims', count(*)
FROM mart.fact_ticket_price f
WHERE NOT EXISTS (SELECT 1 FROM mart.dim_date d WHERE d.date_key = f.departure_date_key)
   OR NOT EXISTS (SELECT 1 FROM mart.dim_date d WHERE d.date_key = f.scrape_date_key)
   OR NOT EXISTS (SELECT 1 FROM mart.dim_corridor c WHERE c.corridor_sk = f.corridor_sk)
   OR NOT EXISTS (SELECT 1 FROM mart.dim_operator o WHERE o.operator_sk = f.operator_sk)
   OR NOT EXISTS (SELECT 1 FROM mart.dim_train_type t WHERE t.train_type_sk = f.train_type_sk)
   OR NOT EXISTS (SELECT 1 FROM mart.dim_class c WHERE c.class_sk = f.class_sk)
   OR NOT EXISTS (SELECT 1 FROM mart.dim_fare x WHERE x.fare_sk = f.fare_sk);

INSERT INTO test_result
SELECT 'ri_corridor_quarter_dims', count(*)
FROM mart.fact_corridor_quarter f
WHERE NOT EXISTS (SELECT 1 FROM mart.dim_date d WHERE d.date_key = f.quarter_date_key)
   OR NOT EXISTS (SELECT 1 FROM mart.dim_corridor c WHERE c.corridor_sk = f.corridor_sk)
   OR NOT EXISTS (SELECT 1 FROM mart.dim_operator o WHERE o.operator_sk = f.operator_sk);

INSERT INTO test_result
SELECT 'ri_revenue_quarter_dims', count(*)
FROM mart.fact_corridor_revenue_quarter f
WHERE NOT EXISTS (SELECT 1 FROM mart.dim_date d WHERE d.date_key = f.quarter_date_key)
   OR NOT EXISTS (SELECT 1 FROM mart.dim_corridor c WHERE c.corridor_sk = f.corridor_sk);

INSERT INTO test_result
SELECT 'ri_price_month_dims', count(*)
FROM mart.fact_price_month f
WHERE NOT EXISTS (SELECT 1 FROM mart.dim_date d WHERE d.date_key = f.month_date_key)
   OR NOT EXISTS (SELECT 1 FROM mart.dim_corridor c WHERE c.corridor_sk = f.corridor_sk)
   OR NOT EXISTS (SELECT 1 FROM mart.dim_operator o WHERE o.operator_sk = f.operator_sk);

INSERT INTO test_result
SELECT 'ri_service_dims', count(*)
FROM mart.fact_service f
WHERE NOT EXISTS (SELECT 1 FROM mart.dim_corridor c WHERE c.corridor_sk = f.corridor_sk)
   OR NOT EXISTS (SELECT 1 FROM mart.dim_operator o WHERE o.operator_sk = f.operator_sk);

-- 2. Row counts staging -> mart (absolute difference) ------------------------
INSERT INTO test_result
SELECT 'count_ticket_price',
       abs((SELECT count(*) FROM staging.stg_ticket_prices WHERE is_available AND price_eur IS NOT NULL)
         - (SELECT count(*) FROM mart.fact_ticket_price));
INSERT INTO test_result
SELECT 'count_corridor_quarter',
       abs((SELECT count(*) FROM staging.stg_cnmc_operator_quarter) - (SELECT count(*) FROM mart.fact_corridor_quarter));
INSERT INTO test_result
SELECT 'count_revenue_quarter',
       abs((SELECT count(*) FROM staging.stg_cnmc_corridor_revenue_quarter) - (SELECT count(*) FROM mart.fact_corridor_revenue_quarter));
INSERT INTO test_result
SELECT 'count_price_month',
       abs((SELECT count(*) FROM staging.stg_cnmc_price_month)
         - (SELECT count(*) FROM mart.fact_price_month) - (SELECT count(*) FROM mart.fact_price_month_market));
INSERT INTO test_result                                   -- every service-day lands in one cell
SELECT 'count_service_train_days',
       abs((SELECT count(*) FROM staging.stg_merits_services) + (SELECT count(*) FROM staging.stg_gtfs_services)
         - (SELECT sum(train_days) FROM mart.fact_service));

-- 3. Ranges ------------------------------------------------------------------
INSERT INTO test_result
SELECT 'range_ticket_price_gt_0', count(*) FROM mart.fact_ticket_price WHERE price_eur <= 0;
INSERT INTO test_result
SELECT 'range_days_ahead_0_60', count(*) FROM mart.fact_ticket_price WHERE days_ahead NOT BETWEEN 0 AND 60;
INSERT INTO test_result
SELECT 'range_departure_after_scrape', count(*) FROM mart.fact_ticket_price WHERE departure_ts < insert_ts;
INSERT INTO test_result
SELECT 'range_cnmc_price_gt_0', count(*) FROM mart.fact_price_month WHERE avg_price_eur <= 0;
INSERT INTO test_result                                   -- the market total is not an operator
SELECT 'no_total_operator', count(*) FROM mart.dim_operator WHERE operator_code = 'TOTAL' OR level NOT IN ('company', 'brand');
INSERT INTO test_result                                   -- one operator level per fact, so Renfe is never counted twice
SELECT 'single_operator_level_per_fact', count(*) FROM (
    SELECT 'corridor_quarter' t, count(DISTINCT o.level) n FROM mart.fact_corridor_quarter f JOIN mart.dim_operator o USING (operator_sk)
    UNION ALL SELECT 'price_month', count(DISTINCT o.level) FROM mart.fact_price_month f JOIN mart.dim_operator o USING (operator_sk) WHERE o.operator_code LIKE 'RENFE%'
    UNION ALL SELECT 'service', count(DISTINCT o.level) FROM mart.fact_service f JOIN mart.dim_operator o USING (operator_sk)
    UNION ALL SELECT 'ticket_price', count(DISTINCT o.level) FROM mart.fact_ticket_price f JOIN mart.dim_operator o USING (operator_sk)) x
WHERE n > 1;
INSERT INTO test_result
SELECT 'range_cnmc_volumes_ge_0', count(*) FROM mart.fact_corridor_quarter
WHERE passengers < 0 OR seats_offered < 0 OR passenger_km < 0 OR seat_km < 0 OR train_km < 0;
INSERT INTO test_result
SELECT 'range_load_factor_le_1', count(*) FROM mart.fact_corridor_quarter
WHERE passenger_km > seat_km;
INSERT INTO test_result
SELECT 'range_service_seats_known', count(*) FROM mart.fact_service WHERE seats_per_train IS NULL;
INSERT INTO test_result
SELECT 'range_trains_per_day_le_n_days', count(*) FROM mart.fact_service WHERE avg_trains_per_day > 10;

SELECT staging.log('test', check_name, bad) FROM test_result ORDER BY check_name;

DO $$
DECLARE failed text;
BEGIN
    SELECT string_agg(check_name || '=' || bad, ', ') INTO failed FROM test_result WHERE bad <> 0;
    IF failed IS NOT NULL THEN
        RAISE EXCEPTION 'Data quality checks failed: %', failed;
    END IF;
    RAISE NOTICE 'test: all % checks passed', (SELECT count(*) FROM test_result);
END $$;
