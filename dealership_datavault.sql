CREATE SCHEMA IF NOT EXISTS dealership_dv;
SET search_path = dealership_dv, public;

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Утилита: согласованная функция хэширования (MD5 HEX)
CREATE OR REPLACE FUNCTION dv_hash(val text) RETURNS TEXT AS $$
BEGIN
  RETURN encode(digest(val, 'md5'), 'hex');
END;$$ LANGUAGE plpgsql STRICT;

-- Hubs
CREATE TABLE IF NOT EXISTS h_customer (
    hk_customer    TEXT PRIMARY KEY,
    bk_type        TEXT NOT NULL,
    bk_full_name   TEXT NOT NULL,
    bk_inn         TEXT,
    load_dts       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    record_source  TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_h_customer_bk ON h_customer(bk_type, bk_full_name, bk_inn);

CREATE TABLE IF NOT EXISTS h_car (
    hk_car         TEXT PRIMARY KEY,
    bk_vin         VARCHAR(17) NOT NULL UNIQUE,
    load_dts       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    record_source  TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS h_salesperson (
    hk_salesperson TEXT PRIMARY KEY,
    bk_full_name   TEXT NOT NULL,
    bk_hired_at    DATE NOT NULL,
    load_dts       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    record_source  TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS h_trim (
    hk_trim        TEXT PRIMARY KEY,
    bk_make        TEXT NOT NULL,
    bk_model       TEXT NOT NULL,
    bk_trim_name   TEXT NOT NULL,
    load_dts       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    record_source  TEXT NOT NULL
);

-- Links
CREATE TABLE IF NOT EXISTS l_sale (
    hk_sale        TEXT PRIMARY KEY,
    hk_customer    TEXT NOT NULL REFERENCES h_customer(hk_customer),
    hk_car         TEXT NOT NULL REFERENCES h_car(hk_car),
    hk_salesperson TEXT NOT NULL REFERENCES h_salesperson(hk_salesperson),
    sale_date      DATE NOT NULL,
    load_dts       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    record_source  TEXT NOT NULL,
    CONSTRAINT uq_l_sale UNIQUE (hk_customer, hk_car, hk_salesperson, sale_date)
);
CREATE INDEX IF NOT EXISTS idx_l_sale_components ON l_sale(hk_customer, hk_car, hk_salesperson);

CREATE TABLE IF NOT EXISTS l_payment (
    hk_payment     TEXT PRIMARY KEY,
    hk_sale        TEXT NOT NULL REFERENCES l_sale(hk_sale),
    bk_reference   TEXT,
    payment_date   DATE NOT NULL,
    load_dts       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    record_source  TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_l_payment_sale ON l_payment(hk_sale);

-- Satellites 
CREATE TABLE IF NOT EXISTS s_customer_core (
    hk_customer    TEXT NOT NULL REFERENCES h_customer(hk_customer),
    load_dts       TIMESTAMPTZ NOT NULL,
    hashdiff       TEXT NOT NULL,
    email          TEXT,
    phone          TEXT,
    is_active      BOOLEAN NOT NULL DEFAULT TRUE,
    record_source  TEXT NOT NULL,
    PRIMARY KEY (hk_customer, load_dts)
);

CREATE TABLE IF NOT EXISTS s_car_spec (
    hk_car         TEXT NOT NULL REFERENCES h_car(hk_car),
    load_dts       TIMESTAMPTZ NOT NULL,
    hashdiff       TEXT NOT NULL,
    make           TEXT NOT NULL,
    model          TEXT NOT NULL,
    year           SMALLINT NOT NULL,
    color          TEXT NOT NULL,
    base_price     NUMERIC(12,2) NOT NULL,
    in_stock       BOOLEAN NOT NULL,
    record_source  TEXT NOT NULL,
    PRIMARY KEY (hk_car, load_dts)
);

CREATE TABLE IF NOT EXISTS s_salesperson_core (
    hk_salesperson TEXT NOT NULL REFERENCES h_salesperson(hk_salesperson),
    load_dts       TIMESTAMPTZ NOT NULL,
    hashdiff       TEXT NOT NULL,
    email          TEXT,
    phone          TEXT,
    is_active      BOOLEAN NOT NULL DEFAULT TRUE,
    record_source  TEXT NOT NULL,
    PRIMARY KEY (hk_salesperson, load_dts)
);

CREATE TABLE IF NOT EXISTS s_sale_fact (
    hk_sale        TEXT NOT NULL REFERENCES l_sale(hk_sale),
    load_dts       TIMESTAMPTZ NOT NULL,
    hashdiff       TEXT NOT NULL,
    list_price     NUMERIC(12,2) NOT NULL,
    discount_amount NUMERIC(12,2) NOT NULL DEFAULT 0,
    status         TEXT NOT NULL,
    record_source  TEXT NOT NULL,
    PRIMARY KEY (hk_sale, load_dts)
);

CREATE TABLE IF NOT EXISTS s_payment_fact (
    hk_payment     TEXT NOT NULL REFERENCES l_payment(hk_payment),
    load_dts       TIMESTAMPTZ NOT NULL,
    hashdiff       TEXT NOT NULL,
    amount         NUMERIC(12,2) NOT NULL,
    method         TEXT NOT NULL,
    record_source  TEXT NOT NULL,
    PRIMARY KEY (hk_payment, load_dts)
);
