-- =============================================================================
-- File:    01_raw/04_merits.sql
-- Purpose: Raw table for the MERITS extract (Renfe, Iryo, Ouigo services on the
--          5 CNMC LD AV end-to-end routes), produced by scripts/merits_to_csv.py.
-- Inputs:  data/processed/merits_services.csv
-- Output:  raw.merits_services
-- =============================================================================

DROP TABLE IF EXISTS raw.merits_services;
CREATE TABLE raw.merits_services (
    operator_code        text,
    operator             text,
    train_number         text,
    corridor_key         text,
    origin_uic           text,
    origin_name          text,
    destination_uic      text,
    destination_name     text,
    departure_time       text,
    departure_day_offset text,
    valid_from           text,
    valid_to             text,
    days_bitmap          text
);
