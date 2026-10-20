-- View untuk dashboard. Aplikasi hanya diberi hak SELECT pada view ini
-- (lihat 04-roles.sh), bukan pada tabel dasar.

CREATE VIEW v_summary AS
SELECT
  (SELECT COUNT(*)                         FROM customers)::int                                   AS total_customers,
  (SELECT COUNT(*)                         FROM orders)::int                                      AS total_orders,
  (SELECT COUNT(*)                         FROM products)::int                                    AS total_products,
  (SELECT COUNT(*)                         FROM employees)::int                                   AS total_employees,
  (SELECT COUNT(*)                         FROM offices)::int                                     AS total_offices,
  (SELECT COUNT(DISTINCT product_line)     FROM products)::int                                    AS total_product_lines,
  (SELECT COUNT(DISTINCT product_vendor)   FROM products)::int                                    AS total_vendors,
  (SELECT COUNT(*) FROM orders WHERE status = 'Shipped')::int                                     AS shipped_orders,
  (SELECT COUNT(*) FROM orders WHERE status = 'On Hold')::int                                     AS on_hold_orders,
  (SELECT COALESCE(SUM(amount), 0)         FROM payments)::float8                                 AS total_payments,
  (SELECT COALESCE(SUM(quantity_ordered * price_each), 0) FROM order_details)::float8             AS total_sales_value;

-- 10 produk dengan kuantitas pesanan terbanyak
CREATE VIEW v_top_products AS
SELECT p.product_code, p.product_name, p.product_line,
       SUM(od.quantity_ordered)::int AS total_ordered
FROM products p
JOIN order_details od ON od.product_code = p.product_code
GROUP BY p.product_code, p.product_name, p.product_line
ORDER BY total_ordered DESC, p.product_name
LIMIT 10;

-- Jumlah pelanggan per negara
CREATE VIEW v_customers_by_country AS
SELECT country, COUNT(*)::int AS total_customers
FROM customers
GROUP BY country
ORDER BY total_customers DESC, country;

-- Kuantitas pesanan per lini produk (semua lini, urut terbanyak)
CREATE VIEW v_product_lines AS
SELECT pl.product_line,
       COALESCE(SUM(od.quantity_ordered), 0)::int AS total_ordered,
       COUNT(DISTINCT p.product_code)::int        AS total_products
FROM product_lines pl
LEFT JOIN products p       ON p.product_line = pl.product_line
LEFT JOIN order_details od ON od.product_code = p.product_code
GROUP BY pl.product_line
ORDER BY total_ordered DESC, pl.product_line;

-- 5 pelanggan dengan jumlah pesanan terbanyak
CREATE VIEW v_top_customers AS
SELECT c.customer_number, c.customer_name, c.country,
       COUNT(o.order_number)::int AS total_orders
FROM customers c
JOIN orders o ON o.customer_number = c.customer_number
GROUP BY c.customer_number, c.customer_name, c.country
ORDER BY total_orders DESC, c.customer_name
LIMIT 5;

-- Pesanan per tahun (nilai penjualan dihitung dari order_details)
CREATE VIEW v_orders_by_year AS
SELECT EXTRACT(YEAR FROM o.order_date)::int AS year,
       COUNT(DISTINCT o.order_number)::int  AS total_orders,
       COALESCE(SUM(od.quantity_ordered * od.price_each), 0)::float8 AS total_sales
FROM orders o
LEFT JOIN order_details od ON od.order_number = o.order_number
GROUP BY 1
ORDER BY 1;

-- Pesanan per bulan
CREATE VIEW v_orders_by_month AS
SELECT EXTRACT(YEAR FROM order_date)::int  AS year,
       EXTRACT(MONTH FROM order_date)::int AS month,
       COUNT(*)::int                       AS total_orders
FROM orders
GROUP BY 1, 2
ORDER BY 1, 2;

-- Pembayaran diterima per tahun
CREATE VIEW v_payments_by_year AS
SELECT EXTRACT(YEAR FROM payment_date)::int AS year,
       SUM(amount)::float8                  AS total_amount,
       COUNT(*)::int                        AS total_payments
FROM payments
GROUP BY 1
ORDER BY 1;

-- Produk yang belum pernah dipesan
CREATE VIEW v_unordered_products AS
SELECT p.product_code, p.product_name, p.product_line, p.product_vendor,
       p.quantity_in_stock::int AS quantity_in_stock
FROM products p
WHERE NOT EXISTS (SELECT 1 FROM order_details od WHERE od.product_code = p.product_code)
ORDER BY p.product_name;

-- Kinerja sales representative
CREATE VIEW v_sales_reps AS
SELECT e.employee_number,
       e.first_name || ' ' || e.last_name AS rep_name,
       ofc.city                            AS office_city,
       COUNT(DISTINCT c.customer_number)::int AS total_customers,
       COUNT(DISTINCT o.order_number)::int    AS total_orders
FROM employees e
JOIN offices ofc  ON ofc.office_code = e.office_code
JOIN customers c  ON c.sales_rep_employee_number = e.employee_number
LEFT JOIN orders o ON o.customer_number = c.customer_number
GROUP BY e.employee_number, e.first_name, e.last_name, ofc.city
ORDER BY total_customers DESC, total_orders DESC, rep_name;

-- Ringkasan per vendor
CREATE VIEW v_vendors AS
SELECT p.product_vendor,
       COUNT(DISTINCT p.product_code)::int                 AS total_products,
       SUM(od.quantity_ordered)::int                       AS total_quantity,
       SUM(od.quantity_ordered * od.price_each)::float8    AS total_sales,
       COUNT(od.order_number)::int                         AS total_order_lines
FROM products p
JOIN order_details od ON od.product_code = p.product_code
GROUP BY p.product_vendor
ORDER BY total_products DESC, total_sales DESC;

-- Pesanan berstatus "On Hold" (tanpa join ke payments agar nilai tidak berlipat)
CREATE VIEW v_on_hold_orders AS
SELECT o.order_number, c.customer_number, c.customer_name, o.order_date,
       COUNT(od.product_code)::int                       AS total_products,
       SUM(od.quantity_ordered * od.price_each)::float8  AS total_price,
       o.status
FROM orders o
JOIN customers c     ON c.customer_number = o.customer_number
JOIN order_details od ON od.order_number = o.order_number
WHERE o.status = 'On Hold'
GROUP BY o.order_number, c.customer_number, c.customer_name, o.order_date, o.status
ORDER BY o.order_number;

-- 5 pesanan dengan waktu pengiriman terlama
CREATE VIEW v_slowest_shipping AS
SELECT c.customer_name, o.order_number, o.order_date, o.shipped_date,
       (o.shipped_date - o.order_date)::int AS days_to_ship
FROM orders o
JOIN customers c ON c.customer_number = o.customer_number
WHERE o.shipped_date IS NOT NULL
ORDER BY days_to_ship DESC, o.order_number
LIMIT 5;

-- Jumlah pesanan per status
CREATE VIEW v_order_status AS
SELECT status, COUNT(*)::int AS total_orders
FROM orders
GROUP BY status
ORDER BY total_orders DESC;

-- Jumlah baris per tabel (untuk panel monitoring)
CREATE VIEW v_table_rowcounts AS
SELECT 'customers'::text AS table_name, COUNT(*)::int AS total_rows FROM customers
UNION ALL SELECT 'employees',     COUNT(*)::int FROM employees
UNION ALL SELECT 'offices',       COUNT(*)::int FROM offices
UNION ALL SELECT 'orders',        COUNT(*)::int FROM orders
UNION ALL SELECT 'order_details', COUNT(*)::int FROM order_details
UNION ALL SELECT 'payments',      COUNT(*)::int FROM payments
UNION ALL SELECT 'product_lines', COUNT(*)::int FROM product_lines
UNION ALL SELECT 'products',      COUNT(*)::int FROM products;
