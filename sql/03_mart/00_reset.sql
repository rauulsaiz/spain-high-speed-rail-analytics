-- =============================================================================
-- File:    03_mart/00_reset.sql
-- Purpose: Drop the mart tables (facts first) so the star schema can be rebuilt
--          from staging in file order.
-- Inputs:  none
-- Output:  empty mart schema
-- =============================================================================

DROP TABLE IF EXISTS mart.bridge_operator_corridor_entry, mart.fact_service, mart.fact_price_month_market, mart.fact_price_month, mart.fact_corridor_revenue_quarter,
                     mart.fact_corridor_quarter, mart.fact_ticket_price CASCADE;
DROP TABLE IF EXISTS mart.dim_fare, mart.dim_class, mart.dim_train_type, mart.dim_operator,
                     mart.dim_corridor, mart.dim_date CASCADE;
