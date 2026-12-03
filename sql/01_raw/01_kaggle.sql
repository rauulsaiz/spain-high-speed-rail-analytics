-- =============================================================================
-- File:    01_raw/01_kaggle.sql
-- Purpose: Raw table for the Kaggle "Spanish High Speed Rail tickets pricing" file
--          (38.7M rows, scraped 2019-04 -> 2020-10). All columns kept as text.
-- Inputs:  data/raw/kaggle_renfe/archive.zip :: thegurus-opendata-renfe-trips.csv
--          (loaded by scripts/load_raw.py with COPY, streamed from the zip)
-- Output:  raw.kaggle_trips
-- =============================================================================

DROP TABLE IF EXISTS raw.kaggle_trips;
CREATE TABLE raw.kaggle_trips (
    id            text,
    company       text,
    origin        text,
    destination   text,
    departure     text,
    arrival       text,
    duration      text,
    vehicle_type  text,
    vehicle_class text,
    price         text,
    fare          text,
    seats         text,
    meta          text,
    insert_date   text
);
