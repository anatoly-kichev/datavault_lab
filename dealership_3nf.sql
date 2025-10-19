CREATE SCHEMA IF NOT EXISTS dealership_3nf;
SET search_path = dealership_3nf, public;

-- Справочник комплектаций/прайса
CREATE TABLE IF NOT EXISTS trim (
    trim_id           BIGSERIAL PRIMARY KEY,
    make              TEXT NOT NULL,
    model             TEXT NOT NULL,
    trim_name         TEXT NOT NULL,
    msrp              NUMERIC(12,2) NOT NULL CHECK (msrp >= 0),
    engine            TEXT NOT NULL,
    transmission      TEXT NOT NULL,
    body_type         TEXT NOT NULL
);
COMMENT ON TABLE trim IS 'Справочник комплектаций (марка/модель/вариант) с РРЦ и ТТХ';

-- Автомобили на складе/в продажах
CREATE TABLE IF NOT EXISTS car (
    car_id            BIGSERIAL PRIMARY KEY,
    vin               VARCHAR(17) UNIQUE NOT NULL,
    make              TEXT NOT NULL,
    model             TEXT NOT NULL,
    trim_id           BIGINT REFERENCES trim(trim_id) ON UPDATE RESTRICT,
    year              SMALLINT NOT NULL CHECK (year BETWEEN 1990 AND EXTRACT(YEAR FROM CURRENT_DATE)::INT + 1),
    color             TEXT NOT NULL,
    in_stock          BOOLEAN NOT NULL DEFAULT TRUE,
    base_price        NUMERIC(12,2) NOT NULL CHECK (base_price >= 0),
    arrived_at        DATE
);
CREATE INDEX IF NOT EXISTS idx_car_trim ON car(trim_id);
CREATE UNIQUE INDEX IF NOT EXISTS uq_car_vin ON car(vin);
COMMENT ON TABLE car IS 'Единицы товара (автомобили)';

-- Клиенты
CREATE TABLE IF NOT EXISTS customer (
    customer_id       BIGSERIAL PRIMARY KEY,
    type              TEXT NOT NULL CHECK (type IN ('PERSON','COMPANY')),
    full_name         TEXT NOT NULL,
    inn               TEXT,
    email             TEXT,
    phone             TEXT,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    is_active         BOOLEAN NOT NULL DEFAULT TRUE,
    CONSTRAINT uq_customer_person UNIQUE NULLS NOT DISTINCT (type, full_name, inn)
);
COMMENT ON TABLE customer IS 'Клиенты автосалона (физ./юр. лица)';

-- Менеджеры по продажам
CREATE TABLE IF NOT EXISTS salesperson (
    salesperson_id    BIGSERIAL PRIMARY KEY,
    full_name         TEXT NOT NULL,
    email             TEXT,
    phone             TEXT,
    hired_at          DATE NOT NULL,
    is_active         BOOLEAN NOT NULL DEFAULT TRUE
);
COMMENT ON TABLE salesperson IS 'Сотрудники отдела продаж';

-- Сделки купли-продажи
CREATE TABLE IF NOT EXISTS sale (
    sale_id           BIGSERIAL PRIMARY KEY,
    sale_date         DATE NOT NULL,
    customer_id       BIGINT NOT NULL REFERENCES customer(customer_id),
    car_id            BIGINT NOT NULL REFERENCES car(car_id),
    salesperson_id    BIGINT NOT NULL REFERENCES salesperson(salesperson_id),
    list_price        NUMERIC(12,2) NOT NULL CHECK (list_price >= 0),
    discount_amount   NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (discount_amount >= 0),
    final_price       NUMERIC(12,2) GENERATED ALWAYS AS (list_price - discount_amount) STORED,
    status            TEXT NOT NULL CHECK (status IN ('NEW','SIGNED','PAID','CANCELLED')),
    CONSTRAINT uq_sale_unique_car UNIQUE (car_id) DEFERRABLE INITIALLY IMMEDIATE
);
CREATE INDEX IF NOT EXISTS idx_sale_dates ON sale(sale_date);
CREATE INDEX IF NOT EXISTS idx_sale_customer ON sale(customer_id);
CREATE INDEX IF NOT EXISTS idx_sale_salesperson ON sale(salesperson_id);
COMMENT ON TABLE sale IS 'Сделки продажи авто';

-- Оплаты по сделкам
CREATE TABLE IF NOT EXISTS payment (
    payment_id        BIGSERIAL PRIMARY KEY,
    sale_id           BIGINT NOT NULL REFERENCES sale(sale_id) ON DELETE CASCADE,
    payment_date      DATE NOT NULL,
    amount            NUMERIC(12,2) NOT NULL CHECK (amount > 0),
    method            TEXT NOT NULL CHECK (method IN ('CASH','CARD','TRANSFER','LOAN')),
    reference         TEXT
);
CREATE INDEX IF NOT EXISTS idx_payment_sale ON payment(sale_id);
CREATE INDEX IF NOT EXISTS idx_payment_date ON payment(payment_date);
COMMENT ON TABLE payment IS 'Оплаты по сделкам';

-- Представления для аналитики
CREATE OR REPLACE VIEW vw_sales_summary AS
SELECT s.sale_id,
       s.sale_date,
       c.full_name       AS customer,
       sp.full_name      AS salesperson,
       car.vin,
       car.make, car.model,
       s.list_price, s.discount_amount, s.final_price, s.status
FROM sale s
JOIN customer c     ON c.customer_id = s.customer_id
JOIN salesperson sp ON sp.salesperson_id = s.salesperson_id
JOIN car            ON car.car_id = s.car_id;
COMMENT ON VIEW vw_sales_summary IS 'Сводная витрина продаж';
