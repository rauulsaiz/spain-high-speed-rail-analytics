-- =============================================================================
-- File:    03_mart/06_dim_fare.sql
-- Purpose: Fare dimension with fare family (Promo / Flexible / Adulto ida / Other),
--          as classified in staging.
-- Inputs:  staging.stg_ticket_prices
-- Output:  mart.dim_fare (surrogate key fare_sk)
-- =============================================================================

CREATE TABLE mart.dim_fare (
    fare_sk        serial PRIMARY KEY,
    fare           text NOT NULL UNIQUE,
    fare_family    text NOT NULL,
    is_refundable  boolean NOT NULL      -- Flexible family allows changes/refunds
);

INSERT INTO mart.dim_fare (fare, fare_family, is_refundable)
SELECT DISTINCT fare, fare_family, fare_family = 'Flexible'
FROM staging.stg_ticket_prices
WHERE fare IS NOT NULL
ORDER BY 2, 1;

SELECT staging.log('dim_fare', 'rows', count(*)) FROM mart.dim_fare;
