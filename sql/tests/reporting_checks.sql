-- =============================================================================
-- File:    tests/reporting_checks.sql
-- Purpose: Each Power BI view (mart.rpt_*) must reproduce the key figures of
--          the analysis queries. Counts mismatching rows (0 = pass) and raises
--          an error if any check fails. Also checks that each view is not empty.
--            rpt_booking_curve   vs q1 views (buckets shared with Q1)
--            rpt_price_vs_2019   vs q7 price index view
--            rpt_supply_by_hour  vs q8 supply view
--            rpt_market_quarter  vs q5 market share view
-- Inputs:  mart.rpt_*, mart.v_q1_*, mart.v_q5_*, mart.v_q7_*, mart.v_q8_*
-- Output:  rows in staging.etl_log (step = 'test_reporting')
-- =============================================================================

CREATE TEMP TABLE rpt_result (check_name text, bad bigint) ON COMMIT DROP;

-- rpt_booking_curve: buckets 0-1, 2-3, 4-7, 8-14, 31-60 exist in both
INSERT INTO rpt_result
SELECT 'booking_curve_vs_q1', count(*)
FROM mart.rpt_booking_curve r
JOIN mart.v_q1_booking_curve a ON a.corridor_key = r.corridor AND a.days_ahead_bucket = r.days_ahead_bucket
JOIN mart.v_q1_fare_closing  b ON b.corridor_key = r.corridor AND b.days_ahead_bucket = r.days_ahead_bucket
WHERE r.median_promo_price_eur    IS DISTINCT FROM a.median_price
   OR r.promo_price_observations  IS DISTINCT FROM a.n_prices
   OR r.median_cheapest_offer_eur IS DISTINCT FROM b.median_min_price
   OR r.pct_trains_without_promo  IS DISTINCT FROM b.pct_without_promo
   OR r.train_day_observations    IS DISTINCT FROM b.train_days;
INSERT INTO rpt_result                       -- every shared bucket was compared
SELECT 'booking_curve_buckets_compared', 15 - count(*)
FROM mart.rpt_booking_curve r
JOIN mart.v_q1_booking_curve a ON a.corridor_key = r.corridor AND a.days_ahead_bucket = r.days_ahead_bucket;

-- rpt_price_vs_2019
INSERT INTO rpt_result
SELECT 'price_vs_2019_vs_q7', count(*)
FROM mart.rpt_price_vs_2019 r
FULL JOIN mart.v_q7_price_index q
       ON q.corridor_key = r.corridor AND q.operator_code = r.operator_code AND q.year = r.year
WHERE (q.operator_code IS DISTINCT FROM 'TOTAL')
  AND (r.corridor IS NULL OR q.corridor_key IS NULL
   OR r.avg_price_eur        IS DISTINCT FROM q.avg_price_apr_sep
   OR r.price_index_2019_100 IS DISTINCT FROM q.index_vs_renfe_2019
   OR r.operator_group       IS DISTINCT FROM q.operator_group);

-- rpt_price_vs_2019 market columns vs q7 'TOTAL' rows
INSERT INTO rpt_result
SELECT 'price_vs_2019_market_vs_q7', count(*)
FROM (SELECT DISTINCT corridor, year, market_avg_price_eur, market_index_2019_100 FROM mart.rpt_price_vs_2019) r
FULL JOIN (SELECT * FROM mart.v_q7_price_index WHERE operator_code = 'TOTAL') q
       ON q.corridor_key = r.corridor AND q.year = r.year
WHERE r.corridor IS NULL OR q.corridor_key IS NULL
   OR r.market_avg_price_eur  IS DISTINCT FROM q.avg_price_apr_sep
   OR r.market_index_2019_100 IS DISTINCT FROM q.index_vs_renfe_2019;

-- Power BI lists only plain views: every rpt_* must be one
INSERT INTO rpt_result
SELECT 'rpt_are_plain_views', count(*) FROM pg_matviews
WHERE schemaname = 'mart' AND matviewname LIKE 'rpt\_%';

-- rpt_supply_by_hour
INSERT INTO rpt_result
SELECT 'supply_by_hour_vs_q8', count(*)
FROM mart.rpt_supply_by_hour r
FULL JOIN mart.v_q8_supply_by_band q
       ON q.corridor_key = r.corridor AND q.operator_code = r.operator_code
      AND left(q.time_band, 1)::int = r.time_band_sort
WHERE r.corridor IS NULL OR q.corridor_key IS NULL
   OR r.seats_per_day     IS DISTINCT FROM q.seats_per_day
   OR r.trains_per_day    IS DISTINCT FROM q.trains_per_day
   OR r.pct_of_band_seats IS DISTINCT FROM q.seat_share_in_band_pct;

-- rpt_market_quarter
INSERT INTO rpt_result
SELECT 'market_quarter_vs_q5', count(*)
FROM mart.rpt_market_quarter r
FULL JOIN mart.v_q5_market_share q
       ON q.corridor_key = r.corridor AND q.operator_code = r.operator_code AND q.quarter_start = r.quarter_start
WHERE r.corridor IS NULL OR q.corridor_key IS NULL
   OR r.passengers       IS DISTINCT FROM q.passengers
   OR r.market_share_pct IS DISTINCT FROM q.share_pct
   OR r.operator_group   IS DISTINCT FROM q.operator_group
   OR (r.entrants_present = 'None (pre-liberalisation)') IS DISTINCT FROM (q.entrants_present = 'pre_liberalisation');

-- Not empty
INSERT INTO rpt_result SELECT 'rpt_booking_curve_not_empty',  (count(*) = 0)::int FROM mart.rpt_booking_curve;
INSERT INTO rpt_result SELECT 'rpt_price_vs_2019_not_empty',  (count(*) = 0)::int FROM mart.rpt_price_vs_2019;
INSERT INTO rpt_result SELECT 'rpt_supply_by_hour_not_empty', (count(*) = 0)::int FROM mart.rpt_supply_by_hour;
INSERT INTO rpt_result SELECT 'rpt_market_quarter_not_empty', (count(*) = 0)::int FROM mart.rpt_market_quarter;

SELECT staging.log('test_reporting', check_name, bad) FROM rpt_result ORDER BY check_name;

DO $$
DECLARE failed text;
BEGIN
    SELECT string_agg(check_name || '=' || bad, ', ') INTO failed FROM rpt_result WHERE bad <> 0;
    IF failed IS NOT NULL THEN
        RAISE EXCEPTION 'Reporting checks failed: %', failed;
    END IF;
    RAISE NOTICE 'test_reporting: all % checks passed', (SELECT count(*) FROM rpt_result);
END $$;
