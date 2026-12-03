-- =============================================================================
-- File:    03_mart/fact_ticket_price.sql
-- Purpose: Fact: one row per observed ticket price (grain: scrape time x train x class x fare).
-- Inputs:  staging.stg_ticket_prices, mart.dim_*
-- Output:  mart.fact_ticket_price
-- Status:  TEMPLATE - logic to be written after EDA of the real data.
-- =============================================================================

