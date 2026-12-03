-- =============================================================================
-- File:    03_mart/01_dim_date.sql
-- Purpose: Daily calendar dimension, 2015-01-01 to 2027-12-31 (covers CNMC from
--          2016, Kaggle 2019 and the 2026-27 timetables).
--          Quarter label follows the CNMC style 'YYYYTn'.
--          is_holiday = fixed-date national holidays only (1 Jan, 6 Jan, 1 May,
--          15 Aug, 12 Oct, 1 Nov, 6 Dec, 8 Dec, 25 Dec); Easter and regional
--          holidays are not flagged by is_holiday.
--          is_easter = Semana Santa 2019 (Thu 18 to Mon 22 April), the only
--          Easter inside the Kaggle price window.
-- Inputs:  generate_series
-- Output:  mart.dim_date (PK date_key = YYYYMMDD)
-- =============================================================================

CREATE TABLE mart.dim_date (
    date_key       int PRIMARY KEY,
    date           date NOT NULL UNIQUE,
    year           smallint NOT NULL,
    quarter        smallint NOT NULL,
    quarter_label  text NOT NULL,
    quarter_start  date NOT NULL,
    month          smallint NOT NULL,
    month_start    date NOT NULL,
    month_name     text NOT NULL,
    iso_dow        smallint NOT NULL,       -- 1 = Monday ... 7 = Sunday
    day_name       text NOT NULL,
    is_weekend     boolean NOT NULL,
    is_holiday     boolean NOT NULL,
    is_easter      boolean NOT NULL DEFAULT false
);

INSERT INTO mart.dim_date
SELECT to_char(d, 'YYYYMMDD')::int,
       d,
       extract(year FROM d),
       extract(quarter FROM d),
       to_char(d, 'YYYY') || 'T' || extract(quarter FROM d),
       date_trunc('quarter', d)::date,
       extract(month FROM d),
       date_trunc('month', d)::date,
       trim(to_char(d, 'Month')),
       extract(isodow FROM d),
       trim(to_char(d, 'Day')),
       extract(isodow FROM d) IN (6, 7),
       to_char(d, 'MM-DD') IN ('01-01','01-06','05-01','08-15','10-12','11-01','12-06','12-08','12-25')
FROM generate_series('2015-01-01'::date, '2027-12-31'::date, interval '1 day') AS g(d0),
     LATERAL (SELECT g.d0::date AS d) x;

UPDATE mart.dim_date SET is_easter = true WHERE date BETWEEN '2019-04-18' AND '2019-04-22';

SELECT staging.log('dim_date', 'easter_days', count(*)) FROM mart.dim_date WHERE is_easter;
SELECT staging.log('dim_date', 'rows', count(*)) FROM mart.dim_date;
