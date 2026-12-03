-- =============================================================================
-- File:    03_mart/05_dim_class.sql
-- Purpose: Seat class dimension. Natural key = class + restriction
--          ('Sólo plaza H' = wheelchair space only). class_rank orders comfort.
-- Inputs:  staging.stg_ticket_prices
-- Output:  mart.dim_class (surrogate key class_sk)
-- =============================================================================

CREATE TABLE mart.dim_class (
    class_sk           serial PRIMARY KEY,
    seat_class         text NOT NULL,
    class_restriction  text NOT NULL DEFAULT '',     -- '' = no restriction
    class_group        text NOT NULL,                -- Turista / Turista Plus / Preferente / Sleeper
    class_rank         smallint NOT NULL,
    UNIQUE (seat_class, class_restriction)
);

INSERT INTO mart.dim_class (seat_class, class_restriction, class_group, class_rank)
SELECT seat_class,
       coalesce(class_restriction, ''),
       CASE WHEN seat_class LIKE 'Cama%' THEN 'Sleeper'
            WHEN seat_class LIKE 'Turista Plus%' THEN 'Turista Plus'
            WHEN seat_class LIKE 'Turista%' THEN 'Turista'
            ELSE seat_class END,
       CASE WHEN seat_class LIKE 'Turista Plus%' THEN 2
            WHEN seat_class LIKE 'Turista%' THEN 1
            WHEN seat_class = 'Preferente' THEN 3
            WHEN seat_class = 'Cama Turista' THEN 4
            ELSE 5 END
FROM (SELECT DISTINCT seat_class, class_restriction
      FROM staging.stg_ticket_prices WHERE seat_class IS NOT NULL) c
ORDER BY 4, 1, 2;

SELECT staging.log('dim_class', 'rows', count(*)) FROM mart.dim_class;
