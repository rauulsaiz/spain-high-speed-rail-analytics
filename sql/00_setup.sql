-- =============================================================================
-- File:    00_setup.sql
-- Purpose: Create the three warehouse layers (raw -> staging -> mart).
--          Run once against database `rail` (createdb rail).
-- Inputs:  none
-- Output:  schemas raw, staging, mart
-- =============================================================================

CREATE SCHEMA IF NOT EXISTS raw;
CREATE SCHEMA IF NOT EXISTS staging;
CREATE SCHEMA IF NOT EXISTS mart;

COMMENT ON SCHEMA raw     IS 'Source files loaded as-is: every column is text, no cleaning.';
COMMENT ON SCHEMA staging IS 'Typed, cleaned and deduplicated tables (one per source entity).';
COMMENT ON SCHEMA mart    IS 'Star schema consumed by the analysis queries and Power BI.';
