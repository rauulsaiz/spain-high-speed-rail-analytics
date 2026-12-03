-- =============================================================================
-- File:    03_mart/03_dim_operator.sql
-- Purpose: Operator dimension at two levels:
--          - company (RENFE, IRYO, OUIGO): CNMC volumes, timetables, Kaggle 2019;
--          - brand (RENFE_AVE, RENFE_AVLO): CNMC prices, which split Renfe brands.
--          Iryo and Ouigo are both company and brand. TOTAL = CNMC market total.
-- Inputs:  none (fixed list)
-- Output:  mart.dim_operator (surrogate key operator_sk)
-- =============================================================================

CREATE TABLE mart.dim_operator (
    operator_sk      serial PRIMARY KEY,
    operator_code    text NOT NULL UNIQUE,
    operator_name    text NOT NULL,
    company          text NOT NULL,      -- operating company
    parent_company   text NOT NULL,      -- group that owns it
    level            text NOT NULL CHECK (level IN ('company', 'brand', 'total')),
    business_model   text,
    entry_date       date               -- start of commercial service on LD high speed
);

INSERT INTO mart.dim_operator (operator_code, operator_name, company, parent_company, level, business_model, entry_date) VALUES
    ('RENFE',      'Renfe',      'Renfe Viajeros', 'Grupo Renfe (Spanish State)',          'company', 'incumbent, AVE + AVLO', NULL),
    ('RENFE_AVE',  'Renfe AVE',  'Renfe Viajeros', 'Grupo Renfe (Spanish State)',          'brand',   'premium',               NULL),
    ('RENFE_AVLO', 'Renfe AVLO', 'Renfe Viajeros', 'Grupo Renfe (Spanish State)',          'brand',   'low cost',              '2021-06-23'),
    ('IRYO',       'Iryo',       'ILSA',           'Trenitalia (FS) / Air Nostrum',        'company', 'premium-mid',           '2022-11-25'),
    ('OUIGO',      'Ouigo',      'OUIGO España',   'SNCF Voyageurs',                       'company', 'low cost',              '2021-05-11'),
    ('TOTAL',      'Market total','-',             '-',                                    'total',   NULL,                    NULL);

SELECT staging.log('dim_operator', 'rows', count(*)) FROM mart.dim_operator;
