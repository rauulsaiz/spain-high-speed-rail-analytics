-- =============================================================================
-- File:    01_raw/05_reference.sql
-- Purpose: Hand-maintained corridor mapping (Kaggle route <-> CNMC corridor/route
--          <-> UIC stations), see docs/data_profile.md.
-- Inputs:  data/reference/corridor_mapping.csv
-- Output:  raw.ref_corridor_mapping
-- =============================================================================

DROP TABLE IF EXISTS raw.ref_corridor_mapping;
CREATE TABLE raw.ref_corridor_mapping (
    corridor_key     text,
    direction        text,
    kaggle_route     text,
    cnmc_corridor    text,
    cnmc_trayecto    text,
    gtfs_origin_stop text,
    gtfs_dest_stop   text,
    status           text
);
