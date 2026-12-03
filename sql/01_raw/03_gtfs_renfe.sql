-- =============================================================================
-- File:    01_raw/03_gtfs_renfe.sql
-- Purpose: Raw tables for the Renfe AVLD GTFS feed (values are padded with spaces
--          in the source; trimming happens in staging).
-- Inputs:  data/raw/gtfs/renfe/*_RENFE_AVLD.zip (latest), files *.txt
-- Output:  raw.gtfs_renfe_{agency, routes, stops, trips, calendar, calendar_dates, stop_times}
-- =============================================================================

DROP TABLE IF EXISTS raw.gtfs_renfe_agency;
CREATE TABLE raw.gtfs_renfe_agency (
    agency_id text, agency_name text, agency_url text, agency_timezone text, agency_lang text, agency_phone text
);

DROP TABLE IF EXISTS raw.gtfs_renfe_routes;
CREATE TABLE raw.gtfs_renfe_routes (
    route_id text, agency_id text, route_short_name text, route_long_name text, route_desc text,
    route_type text, route_url text, route_color text, route_text_color text
);

DROP TABLE IF EXISTS raw.gtfs_renfe_stops;
CREATE TABLE raw.gtfs_renfe_stops (
    stop_id text, stop_code text, stop_name text, stop_desc text, stop_lat text, stop_lon text, zone_id text,
    stop_url text, location_type text, parent_station text, stop_timezone text, wheelchair_boarding text
);

DROP TABLE IF EXISTS raw.gtfs_renfe_trips;
CREATE TABLE raw.gtfs_renfe_trips (
    route_id text, service_id text, trip_id text, trip_headsign text, trip_short_name text,
    direction_id text, block_id text, shape_id text, wheelchair_accessible text
);

DROP TABLE IF EXISTS raw.gtfs_renfe_calendar;
CREATE TABLE raw.gtfs_renfe_calendar (
    service_id text, monday text, tuesday text, wednesday text, thursday text, friday text,
    saturday text, sunday text, start_date text, end_date text
);

DROP TABLE IF EXISTS raw.gtfs_renfe_calendar_dates;
CREATE TABLE raw.gtfs_renfe_calendar_dates (
    service_id text, date text, exception_type text
);

DROP TABLE IF EXISTS raw.gtfs_renfe_stop_times;
CREATE TABLE raw.gtfs_renfe_stop_times (
    trip_id text, arrival_time text, departure_time text, stop_id text, stop_sequence text,
    stop_headsign text, pickup_type text, drop_off_type text, shape_dist_traveled text
);
