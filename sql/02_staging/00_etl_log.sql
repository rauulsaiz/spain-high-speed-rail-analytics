-- =============================================================================
-- File:    02_staging/00_etl_log.sql
-- Purpose: Small log table where each staging step records row counts and checks,
--          so the pipeline documents itself (see docs/data_profile.md, "Decisions").
-- Inputs:  none
-- Output:  staging.etl_log, function staging.log()
-- =============================================================================

CREATE TABLE IF NOT EXISTS staging.etl_log (
    logged_at  timestamptz NOT NULL DEFAULT now(),
    step       text        NOT NULL,
    metric     text        NOT NULL,
    value      numeric
);

-- Log a metric and echo it as a NOTICE (printed by scripts/run_sql.py).
CREATE OR REPLACE FUNCTION staging.log(p_step text, p_metric text, p_value numeric)
RETURNS void LANGUAGE plpgsql AS $$
BEGIN
    INSERT INTO staging.etl_log (step, metric, value) VALUES (p_step, p_metric, p_value);
    RAISE NOTICE '%: % = %', p_step, p_metric,
        coalesce(CASE WHEN p_metric LIKE '%yyyy%' THEN p_value::text            -- dates logged as YYYYMMDD
                      ELSE rtrim(rtrim(to_char(p_value, 'FM999,999,999,990.999'), '0'), '.') END, 'NULL');
END $$;
