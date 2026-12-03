-- =============================================================================
-- File:    02_staging/01_stg_corridor_mapping.sql
-- Purpose: Typed corridor mapping: one row per directed Kaggle route, with the
--          CNMC corridor (volumes), the CNMC end-to-end route (prices) and the UIC
--          stations at both ends.
-- Inputs:  raw.ref_corridor_mapping
-- Output:  staging.stg_corridor_mapping
-- =============================================================================

DROP TABLE IF EXISTS staging.stg_corridor_mapping;
CREATE TABLE staging.stg_corridor_mapping AS
SELECT
    btrim(kaggle_route)                                   AS kaggle_route,
    btrim(corridor_key)                                   AS corridor_key,
    split_part(direction, '>', 1)                         AS origin_code,
    split_part(direction, '>', 2)                         AS destination_code,
    btrim(cnmc_corridor)                                  AS cnmc_corridor,
    nullif(btrim(cnmc_trayecto), '')                      AS cnmc_trayecto,
    string_to_array(btrim(gtfs_origin_stop), '|')         AS origin_uics,
    string_to_array(btrim(gtfs_dest_stop), '|')           AS destination_uics,
    btrim(cnmc_corridor) <> 'Resto'                       AS is_ld_av_corridor,   -- one of the 5 CNMC LD AV corridors
    nullif(btrim(cnmc_trayecto), '') IS NOT NULL          AS is_endpoint_route,   -- Madrid <-> corridor end city
    btrim(status)                                         AS status
FROM raw.ref_corridor_mapping;

ALTER TABLE staging.stg_corridor_mapping ADD PRIMARY KEY (kaggle_route);

SELECT staging.log('stg_corridor_mapping', 'rows', count(*)) FROM staging.stg_corridor_mapping;
SELECT staging.log('stg_corridor_mapping', 'rows_not_confirmed', count(*) FILTER (WHERE status <> 'confirmed'))
FROM staging.stg_corridor_mapping;
