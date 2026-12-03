-- =============================================================================
-- File:    03_mart/04_dim_train_type.sql
-- Purpose: Train type dimension (Kaggle 2019 Renfe products).
--          Types with a '-' (e.g. AVE-LD, MD-AVE) are connections of two trains,
--          except AVE-TGV, which is one through train (Renfe-SNCF).
-- Inputs:  staging.stg_ticket_prices
-- Output:  mart.dim_train_type (surrogate key train_type_sk)
-- =============================================================================

CREATE TABLE mart.dim_train_type (
    train_type_sk    serial PRIMARY KEY,
    train_type       text NOT NULL UNIQUE,
    product_family   text NOT NULL,
    is_high_speed    boolean NOT NULL,   -- runs on the high-speed network end to end
    is_connection    boolean NOT NULL
);

INSERT INTO mart.dim_train_type (train_type, product_family, is_high_speed, is_connection)
SELECT train_type,
       CASE WHEN train_type LIKE '%-%' AND train_type <> 'AVE-TGV' THEN 'Connection'
            WHEN train_type IN ('AVE', 'AVE-TGV') THEN 'AVE'
            WHEN train_type = 'AV CITY'           THEN 'AV City'
            WHEN train_type = 'ALVIA'             THEN 'Alvia'
            WHEN train_type = 'INTERCITY'         THEN 'Intercity'
            WHEN train_type IN ('LD', 'TRENHOTEL') THEN 'Conventional long distance'
            ELSE 'Regional / medium distance' END,
       train_type IN ('AVE', 'AVE-TGV', 'AV CITY'),
       train_type LIKE '%-%' AND train_type <> 'AVE-TGV'
FROM (SELECT DISTINCT train_type FROM staging.stg_ticket_prices WHERE train_type IS NOT NULL) t
ORDER BY 1;

SELECT staging.log('dim_train_type', 'rows', count(*)) FROM mart.dim_train_type;
