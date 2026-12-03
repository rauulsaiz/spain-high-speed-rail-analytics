-- =============================================================================
-- File:    00_setup.sql
-- Purpose: Create the three warehouse layers (raw -> staging -> mart).
-- Inputs:  none
-- Output:  schemas raw, staging, mart
-- =============================================================================

CREATE SCHEMA IF NOT EXISTS raw;
CREATE SCHEMA IF NOT EXISTS staging;
CREATE SCHEMA IF NOT EXISTS mart;
