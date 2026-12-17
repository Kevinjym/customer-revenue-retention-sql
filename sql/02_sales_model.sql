-- 1. Classify positive, non-cancellation sales candidates.
CREATE OR REPLACE VIEW public.v_sales_candidates AS
SELECT
    invoice_no,
    stock_code,
    description,
    quantity,
    invoice_date,
    unit_price,
    customer_id,
    country,
    quantity * unit_price AS line_value_gbp,
    CASE
        WHEN NULLIF(TRIM(stock_code), '') IS NULL
            THEN 'Missing product code'
        WHEN UPPER(TRIM(stock_code)) IN ('DOT', 'POST', 'C2')
            THEN 'Shipping'
        WHEN UPPER(TRIM(stock_code)) = 'AMAZONFEE'
            THEN 'Platform fee'
        WHEN UPPER(TRIM(stock_code)) = 'BANK CHARGES'
            THEN 'Bank charges'
        WHEN UPPER(TRIM(stock_code)) IN ('B', 'D')
            THEN 'Accounting adjustment or discount'
        WHEN UPPER(TRIM(stock_code)) = 'M'
            THEN 'Manual review'
        WHEN UPPER(TRIM(stock_code)) LIKE 'GIFT!_%' ESCAPE '!'
            THEN 'Gift voucher'
        WHEN UPPER(TRIM(stock_code)) = 'S'
            THEN 'Samples'
        ELSE 'Merchandise'
    END AS charge_type
FROM public.raw_transactions
WHERE invoice_no NOT ILIKE 'C%'
  AND quantity > 0
  AND unit_price > 0;


-- 2. Eligible merchandise lines.
-- Missing invoice identifiers/dates cannot support order/time metrics.
CREATE OR REPLACE VIEW public.v_sales_lines AS
SELECT *
FROM public.v_sales_candidates
WHERE charge_type = 'Merchandise'
  AND NULLIF(TRIM(invoice_no), '') IS NOT NULL
  AND invoice_date IS NOT NULL;


-- 3. One row per eligible purchase invoice.
-- Customer consistency was checked in the data quality audit.
CREATE OR REPLACE VIEW public.v_sales_orders AS
SELECT
    invoice_no,
    MIN(invoice_date) AS order_date,
    MAX(customer_id) AS customer_id,
    COUNT(*) AS line_count,
    SUM(quantity) AS units,
    SUM(line_value_gbp) AS merchandise_sales_gbp
FROM public.v_sales_lines
GROUP BY invoice_no;




-- PART A:
SELECT
    charge_type,
    COUNT(*) AS line_count,
    SUM(line_value_gbp) AS value_gbp
FROM public.v_sales_candidates
GROUP BY charge_type
ORDER BY value_gbp DESC;




-- PART B
WITH line_totals AS (
    SELECT
        COUNT(DISTINCT invoice_no) AS line_level_orders,
        SUM(line_value_gbp) AS line_level_sales
    FROM public.v_sales_lines
),
order_totals AS (
    SELECT
        COUNT(*) AS order_level_orders,
        SUM(merchandise_sales_gbp) AS order_level_sales
    FROM public.v_sales_orders
)
SELECT
    l.line_level_orders,
    o.order_level_orders,
    l.line_level_sales - o.order_level_sales
        AS sales_difference_gbp,
    (
        SELECT COUNT(*)
        FROM public.v_sales_candidates
        WHERE charge_type = 'Merchandise'
          AND (
              NULLIF(TRIM(invoice_no), '') IS NULL
              OR invoice_date IS NULL
          )
    ) AS merchandise_rows_missing_order_key_or_date
FROM line_totals l
CROSS JOIN order_totals o;





-- PART C

SELECT
    COUNT(*) AS purchase_orders,
    COUNT(DISTINCT customer_id) AS identified_customers,

    ROUND(SUM(merchandise_sales_gbp), 2)
        AS gross_merchandise_sales_gbp,

    ROUND(
        SUM(merchandise_sales_gbp) / NULLIF(COUNT(*), 0),
        2
    ) AS merchandise_aov_gbp,

    ROUND(
        SUM(merchandise_sales_gbp)
            FILTER (WHERE customer_id IS NOT NULL),
        2
    ) AS identified_customer_sales_gbp,

    ROUND(
        SUM(merchandise_sales_gbp)
            FILTER (WHERE customer_id IS NULL),
        2
    ) AS unidentified_customer_sales_gbp,

    ROUND(
        100.0 * COUNT(*) FILTER (WHERE customer_id IS NULL)
        / NULLIF(COUNT(*), 0),
        2
    ) AS unidentified_order_pct,

    MIN(order_date) AS first_purchase,
    MAX(order_date) AS last_purchase
FROM public.v_sales_orders;