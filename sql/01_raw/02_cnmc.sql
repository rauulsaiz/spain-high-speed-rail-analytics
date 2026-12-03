-- =============================================================================
-- File:    01_raw/02_cnmc.sql
-- Purpose: Raw tables for the four CNMCData rail files. Source: ';' separator,
--          ',' decimal, UTF-8 with BOM. Columns renamed to snake_case, by position.
-- Inputs:  data/raw/cnmc/ds_24406_1.csv, ds_24408_1.csv, ds_24409_1.csv, ds_24410_1.csv
-- Output:  raw.cnmc_ds24406, raw.cnmc_ds24408, raw.cnmc_ds24409, raw.cnmc_ds24410
-- =============================================================================

-- Quarterly indicators by product, corridor, company and service type (2016T1 ->)
DROP TABLE IF EXISTS raw.cnmc_ds24406;
CREATE TABLE raw.cnmc_ds24406 (
    trimestre          text,   -- Trimestre
    tipo_producto      text,   -- Tipo de producto
    corredor           text,   -- Corredor
    empresa            text,   -- Empresa
    tipo_servicio      text,   -- Tipo de servicio
    ingresos_eur       text,   -- Ingresos por venta de billetes (€)
    plazas_ofertadas   text,   -- Plazas Ofertadas (Núm)
    plazas_km          text,   -- Plazas.km Ofertadas (Plazas.km)
    tren_km            text,   -- Tren.km (Tren.km)
    viajeros           text,   -- Viajeros (Núm)
    viajeros_km        text    -- Viajeros.km (Viajeros.km)
);

-- Seats offered and passengers (millions) by quarter, corridor and company
DROP TABLE IF EXISTS raw.cnmc_ds24408;
CREATE TABLE raw.cnmc_ds24408 (
    trimestre          text,   -- Trimestre
    corredor           text,   -- Corredor
    empresa            text,   -- Empresa
    plazas_mill        text,   -- Plazas Ofertadas (Mill.)
    viajeros_mill      text    -- Viajeros (Mill.)
);

-- Average quarterly price by route and company (2022T4 ->)
DROP TABLE IF EXISTS raw.cnmc_ds24409;
CREATE TABLE raw.cnmc_ds24409 (
    trimestre          text,   -- Trimestre
    empresa            text,   -- Empresa
    tipo_servicio      text,   -- Tipo de servicio
    tipo_producto      text,   -- Tipo de producto
    trayecto           text,   -- Trayecto
    precio_eur         text    -- Precio (€)
);

-- Average monthly price by route and company (2022-11 ->)
DROP TABLE IF EXISTS raw.cnmc_ds24410;
CREATE TABLE raw.cnmc_ds24410 (
    mes                text,   -- Mes (YYYY-MM)
    empresa            text,   -- Empresa
    tipo_servicio      text,   -- Tipo de servicio
    tipo_producto      text,   -- Tipo de producto
    trayecto           text,   -- Trayecto
    precio_eur         text    -- Precio (€)
);
