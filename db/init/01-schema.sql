-- Skema PostgreSQL untuk Axon Classic Cars (adaptasi dari MySQL "classicmodels")
-- Dijalankan otomatis oleh image postgres saat volume data masih kosong.

CREATE TABLE offices (
  office_code   VARCHAR(10) PRIMARY KEY,
  city          VARCHAR(50) NOT NULL,
  phone         VARCHAR(50) NOT NULL,
  address_line1 VARCHAR(50) NOT NULL,
  address_line2 VARCHAR(50),
  state         VARCHAR(50),
  country       VARCHAR(50) NOT NULL,
  postal_code   VARCHAR(15) NOT NULL,
  territory     VARCHAR(10) NOT NULL
);

CREATE TABLE employees (
  employee_number INTEGER PRIMARY KEY,
  last_name       VARCHAR(50)  NOT NULL,
  first_name      VARCHAR(50)  NOT NULL,
  extension       VARCHAR(10)  NOT NULL,
  email           VARCHAR(100) NOT NULL,
  office_code     VARCHAR(10)  NOT NULL REFERENCES offices (office_code),
  reports_to      INTEGER REFERENCES employees (employee_number) DEFERRABLE INITIALLY DEFERRED,
  job_title       VARCHAR(50)  NOT NULL
);

CREATE TABLE customers (
  customer_number           INTEGER PRIMARY KEY,
  customer_name             VARCHAR(50) NOT NULL,
  contact_last_name         VARCHAR(50) NOT NULL,
  contact_first_name        VARCHAR(50) NOT NULL,
  phone                     VARCHAR(50) NOT NULL,
  address_line1             VARCHAR(50) NOT NULL,
  address_line2             VARCHAR(50),
  city                      VARCHAR(50) NOT NULL,
  state                     VARCHAR(50),
  postal_code               VARCHAR(15),
  country                   VARCHAR(50) NOT NULL,
  sales_rep_employee_number INTEGER REFERENCES employees (employee_number),
  credit_limit              NUMERIC(10,2)
);

CREATE TABLE product_lines (
  product_line     VARCHAR(50) PRIMARY KEY,
  text_description VARCHAR(4000)
);

CREATE TABLE products (
  product_code        VARCHAR(15) PRIMARY KEY,
  product_name        VARCHAR(70)   NOT NULL,
  product_line        VARCHAR(50)   NOT NULL REFERENCES product_lines (product_line),
  product_scale       VARCHAR(10)   NOT NULL,
  product_vendor      VARCHAR(50)   NOT NULL,
  product_description TEXT          NOT NULL,
  quantity_in_stock   SMALLINT      NOT NULL,
  buy_price           NUMERIC(10,2) NOT NULL,
  msrp                NUMERIC(10,2) NOT NULL
);

CREATE TABLE orders (
  order_number    INTEGER PRIMARY KEY,
  order_date      DATE        NOT NULL,
  required_date   DATE        NOT NULL,
  shipped_date    DATE,
  status          VARCHAR(15) NOT NULL,
  comments        TEXT,
  customer_number INTEGER     NOT NULL REFERENCES customers (customer_number)
);

CREATE TABLE order_details (
  order_number      INTEGER       NOT NULL REFERENCES orders (order_number),
  product_code      VARCHAR(15)   NOT NULL REFERENCES products (product_code),
  quantity_ordered  INTEGER       NOT NULL CHECK (quantity_ordered > 0),
  price_each        NUMERIC(10,2) NOT NULL,
  order_line_number SMALLINT      NOT NULL,
  PRIMARY KEY (order_number, product_code)
);

CREATE TABLE payments (
  customer_number INTEGER       NOT NULL REFERENCES customers (customer_number),
  check_number    VARCHAR(50)   NOT NULL,
  payment_date    DATE          NOT NULL,
  amount          NUMERIC(10,2) NOT NULL,
  PRIMARY KEY (customer_number, check_number)
);

CREATE INDEX idx_employees_office  ON employees (office_code);
CREATE INDEX idx_customers_rep     ON customers (sales_rep_employee_number);
CREATE INDEX idx_customers_country ON customers (country);
CREATE INDEX idx_products_line     ON products (product_line);
CREATE INDEX idx_products_vendor   ON products (product_vendor);
CREATE INDEX idx_orders_customer   ON orders (customer_number);
CREATE INDEX idx_orders_date       ON orders (order_date);
CREATE INDEX idx_orders_status     ON orders (status);
CREATE INDEX idx_details_product   ON order_details (product_code);
CREATE INDEX idx_payments_date     ON payments (payment_date);
