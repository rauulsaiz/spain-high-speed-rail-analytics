-- =============================================================================
-- File:    03_mart/07_bridge_operator_corridor_entry.sql
-- Purpose: Entry (and exit) date of each competitor / Renfe low-cost brand per
--          CNMC corridor, used to tag quarters before / after each entry in
--          Q5 and Q7. Renfe AVE is the incumbent everywhere (no row).
--          Sources: CNMC, balance de la liberalización (2025) for MAD-BCN;
--          Ouigo MAD-VLC 2022-10-07 from press coverage of the first service
--          (Valencia Plaza, El Independiente, Ouigo news); other dates as
--          decided in docs/data_profile.md.
--          AVLO MAD-VLC 2022-02-21 (El Independiente) and AVLO MAD-ALC
--          2023-03-27 (Forbes / Europa Press, press of the day; Wikipedia gives
--          2023-03-28).
--          NOTE: the CNMC price series start in late 2022 (Nov 2022) because
--          that is when CNMC began collecting prices, not when the operators
--          entered. Do not read the first CNMC month as an entry date.
--          exit_date AVLO MAD-BCN 2025-09-08 (Wikipedia); the CNMC price series
--          (ds24410) still has AVLO MAD-BCN prices for 2025-10, see findings.md.
-- Inputs:  fixed list, mart.dim_operator, mart.dim_corridor
-- Output:  mart.bridge_operator_corridor_entry
-- =============================================================================

CREATE TABLE mart.bridge_operator_corridor_entry (
    operator_sk   int  NOT NULL REFERENCES mart.dim_operator (operator_sk),
    corridor_sk   int  NOT NULL REFERENCES mart.dim_corridor (corridor_sk),
    entry_date    date NOT NULL,
    exit_date     date,
    source        text NOT NULL,
    PRIMARY KEY (operator_sk, corridor_sk),
    CHECK (exit_date IS NULL OR exit_date > entry_date)
);

INSERT INTO mart.bridge_operator_corridor_entry (operator_sk, corridor_sk, entry_date, exit_date, source)
SELECT o.operator_sk, c.corridor_sk, v.entry_date::date, v.exit_date::date, v.source
FROM (VALUES
    ('OUIGO',      'MAD-BCN', '2021-05-11', NULL,         'CNMC liberalisation review 2025'),
    ('RENFE_AVLO', 'MAD-BCN', '2021-06-23', '2025-09-08', 'CNMC liberalisation review 2025; exit: Wikipedia'),
    ('IRYO',       'MAD-BCN', '2022-11-25', NULL,         'CNMC liberalisation review 2025'),
    ('OUIGO',      'MAD-VLC', '2022-10-07', NULL,         'Press: first Ouigo Madrid-Valencia service, 7 Oct 2022'),
    ('RENFE_AVLO', 'MAD-VLC', '2022-02-21', NULL,         'El Independiente'),
    ('IRYO',       'MAD-VLC', '2022-12-16', NULL,         'project decision (data_profile.md)'),
    ('IRYO',       'MAD-SVQ', '2023-03-31', NULL,         'project decision (data_profile.md)'),
    ('RENFE_AVLO', 'MAD-SVQ', '2023-06-01', NULL,         'project decision (data_profile.md)'),
    ('OUIGO',      'MAD-SVQ', '2025-01-16', NULL,         'project decision (data_profile.md)'),
    ('IRYO',       'MAD-AGP', '2023-03-31', NULL,         'project decision (data_profile.md)'),
    ('RENFE_AVLO', 'MAD-AGP', '2023-06-01', NULL,         'project decision (data_profile.md)'),
    ('OUIGO',      'MAD-AGP', '2025-01-16', NULL,         'project decision (data_profile.md)'),
    ('OUIGO',      'MAD-ALC', '2023-04-27', NULL,         'project decision (data_profile.md)'),
    ('IRYO',       'MAD-ALC', '2023-06-02', NULL,         'project decision (data_profile.md)'),
    ('RENFE_AVLO', 'MAD-ALC', '2023-03-27', NULL,         'Forbes / Europa Press (Wikipedia: 2023-03-28)')
) AS v (operator_code, corridor_key, entry_date, exit_date, source)
JOIN mart.dim_operator o ON o.operator_code = v.operator_code
JOIN mart.dim_corridor c ON c.corridor_key = v.corridor_key;

CREATE INDEX ON mart.bridge_operator_corridor_entry (corridor_sk);

SELECT staging.log('bridge_operator_corridor_entry', 'rows', count(*)) FROM mart.bridge_operator_corridor_entry;
