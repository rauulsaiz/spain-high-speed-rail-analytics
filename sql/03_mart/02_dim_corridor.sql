-- =============================================================================
-- File:    03_mart/02_dim_corridor.sql
-- Purpose: Corridor dimension at city-pair level (corridor_key, e.g. MAD-BCN),
--          one row for both directions. Built from the confirmed mapping.
--          CNMC facts (which only exist per end-to-end corridor) attach to the
--          end-point row (is_endpoint_route). A synthetic RESTO row holds the
--          CNMC "Resto" revenue line.
-- Inputs:  staging.stg_corridor_mapping
-- Output:  mart.dim_corridor (surrogate key corridor_sk)
-- =============================================================================

CREATE TABLE mart.dim_corridor (
    corridor_sk         serial PRIMARY KEY,
    corridor_key        text NOT NULL UNIQUE,
    origin_code         text NOT NULL,
    destination_code    text NOT NULL,
    cnmc_corridor       text NOT NULL,     -- CNMC corridor the city pair belongs to
    cnmc_trayecto       text,              -- set only for the 5 CNMC end-to-end routes
    is_ld_av_corridor   boolean NOT NULL,
    is_endpoint_route   boolean NOT NULL,
    corridor_label      text NOT NULL
);

INSERT INTO mart.dim_corridor (corridor_key, origin_code, destination_code, cnmc_corridor,
                               cnmc_trayecto, is_ld_av_corridor, is_endpoint_route, corridor_label)
SELECT corridor_key,
       split_part(corridor_key, '-', 1),
       split_part(corridor_key, '-', 2),
       max(cnmc_corridor),
       max(cnmc_trayecto),
       bool_and(is_ld_av_corridor),
       bool_or(is_endpoint_route),
       coalesce(max(cnmc_trayecto), corridor_key)
FROM staging.stg_corridor_mapping
GROUP BY corridor_key
UNION ALL
SELECT 'RESTO', 'RESTO', 'RESTO', 'Resto', NULL, false, false, 'Other corridors (CNMC "Resto")'
ORDER BY 1;

SELECT staging.log('dim_corridor', 'rows', count(*)) FROM mart.dim_corridor;
