-- =============================================================================
-- File:    tests/data_quality_checks.sql
-- Purpose: Data quality checks: nulls in key columns, duplicate grains, out-of-range values (prices, dates, load factors).
-- Inputs:  staging.* and mart.* tables
-- Output:  result set of failed checks (expected: 0 rows)
-- Status:  TEMPLATE - logic to be written after EDA of the real data.
-- =============================================================================

