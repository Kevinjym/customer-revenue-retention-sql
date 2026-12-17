-- Confirm the connected database
SELECT current_database();

-- Basic dataset overview

SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT invoice_no) AS total_invoices,
    COUNT(DISTINCT customer_id) AS total_customers,
    COUNT(DISTINCT stock_code) AS total_products,
    MIN(invoice_date) AS first_date,
    MAX(invoice_date) AS last_date
FROM public.raw_transactions;



-- Missing values

SELECT
    COUNT(*) FILTER (
        WHERE invoice_no IS NULL
    ) AS missing_invoice,

    COUNT(*) FILTER (
        WHERE stock_code IS NULL
    ) AS missing_stock_code,

    COUNT(*) FILTER (
        WHERE description IS NULL
    ) AS missing_description,

    COUNT(*) FILTER (
        WHERE customer_id IS NULL
    ) AS missing_customer,

    COUNT(*) FILTER (
        WHERE invoice_date IS NULL
    ) AS missing_date

FROM public.raw_transactions;


-- Transaction checks

SELECT
    COUNT(*) FILTER (
        WHERE quantity < 0
    ) AS negative_quantity,

    COUNT(*) FILTER (
        WHERE quantity = 0
    ) AS zero_quantity,

    COUNT(*) FILTER (
        WHERE unit_price <= 0
    ) AS non_positive_price,

    COUNT(*) FILTER (
        WHERE invoice_no LIKE 'C%'
    ) AS cancelled_rows

FROM public.raw_transactions;


-- Check blank descriptions and transaction flags

SELECT
    COUNT(*) FILTER (
        WHERE description = ''
    ) AS blank_description,

    COUNT(*) FILTER (
        WHERE TRIM(description) = ''
    ) AS empty_or_whitespace_description,

    COUNT(*) FILTER (
        WHERE quantity < 0
          AND invoice_no LIKE 'C%'
    ) AS cancelled_negative,

    COUNT(*) FILTER (
        WHERE quantity < 0
          AND invoice_no NOT LIKE 'C%'
    ) AS noncancel_negative,

    COUNT(*) FILTER (
        WHERE unit_price = 0
    ) AS zero_price,

    COUNT(*) FILTER (
        WHERE unit_price < 0
    ) AS negative_price

FROM public.raw_transactions;



-- Negative quantities without cancellation flag

SELECT
    stock_code,
    description,
    COUNT(*) AS line_count,
    SUM(quantity) AS total_quantity
FROM public.raw_transactions
WHERE quantity < 0
  AND invoice_no NOT LIKE 'C%'
GROUP BY stock_code, description
ORDER BY line_count DESC
LIMIT 20;



-- Inspect negative price records

SELECT
    invoice_no,
    stock_code,
    description,
    quantity,
    unit_price,
    customer_id,
    invoice_date
FROM public.raw_transactions
WHERE unit_price < 0;



-- Check negative quantities without cancellation flag

SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT invoice_no) AS total_invoices,
    COUNT(*) FILTER (
        WHERE customer_id IS NULL
    ) AS missing_customer,
    COUNT(*) FILTER (
        WHERE TRIM(COALESCE(description, '')) = ''
    ) AS blank_description,
    COUNT(*) FILTER (
        WHERE unit_price = 0
    ) AS zero_price,
    COUNT(*) FILTER (
        WHERE unit_price > 0
    ) AS positive_price
FROM public.raw_transactions
WHERE quantity < 0
  AND invoice_no NOT LIKE 'C%';




-- Descriptions for non-cancellation negative quantities

SELECT
    description,
    COUNT(*) AS line_count
FROM public.raw_transactions
WHERE quantity < 0
  AND invoice_no NOT LIKE 'C%'
  AND TRIM(COALESCE(description, '')) <> ''
GROUP BY description
ORDER BY line_count DESC
LIMIT 20;



-- Check identical source rows

SELECT
    invoice_no,
    stock_code,
    description,
    quantity,
    invoice_date,
    unit_price,
    customer_id,
    country,
    COUNT(*) AS row_count
FROM public.raw_transactions
GROUP BY
    invoice_no,
    stock_code,
    description,
    quantity,
    invoice_date,
    unit_price,
    customer_id,
    country
HAVING COUNT(*) > 1
ORDER BY row_count DESC
LIMIT 20;



-- Summary of identical rows

WITH row_counts AS (
    SELECT
        invoice_no,
        stock_code,
        description,
        quantity,
        invoice_date,
        unit_price,
        customer_id,
        country,
        COUNT(*) AS copies
    FROM public.raw_transactions
    GROUP BY
        invoice_no,
        stock_code,
        description,
        quantity,
        invoice_date,
        unit_price,
        customer_id,
        country
)

SELECT
    COUNT(*) FILTER (
        WHERE copies > 1
    ) AS duplicate_groups,

    COALESCE(SUM(copies) FILTER (
        WHERE copies > 1
    ), 0) AS rows_in_duplicate_groups,

    SUM(copies - 1) AS extra_copies

FROM row_counts;



-- Check invoice-level consistency

WITH invoice_check AS (
    SELECT
        invoice_no,
        COUNT(DISTINCT customer_id) AS customer_count,
        COUNT(DISTINCT invoice_date) AS date_count,
        COUNT(*) FILTER (
            WHERE customer_id IS NULL
        ) AS missing_customer_rows,
        COUNT(*) FILTER (
            WHERE customer_id IS NOT NULL
        ) AS identified_customer_rows
    FROM public.raw_transactions
    GROUP BY invoice_no
)

SELECT
    COUNT(*) FILTER (
        WHERE customer_count > 1
    ) AS multiple_customers,

    COUNT(*) FILTER (
        WHERE date_count > 1
    ) AS multiple_dates,

    COUNT(*) FILTER (
        WHERE missing_customer_rows > 0
          AND identified_customer_rows > 0
    ) AS mixed_customer_ids
FROM invoice_check;



-- Review invoices with different timestamps

WITH invoice_times AS (
    SELECT
        invoice_no,
        COUNT(*) AS line_count,
        COUNT(DISTINCT invoice_date) AS timestamp_count,
        COUNT(DISTINCT invoice_date::date) AS date_count,
        MIN(invoice_date) AS first_time,
        MAX(invoice_date) AS last_time
    FROM public.raw_transactions
    GROUP BY invoice_no
    HAVING COUNT(DISTINCT invoice_date) > 1
)

SELECT
    invoice_no,
    line_count,
    timestamp_count,
    date_count,
    first_time,
    last_time
FROM invoice_times
ORDER BY last_time - first_time DESC
LIMIT 20;



-- Summary of invoice timestamp differences

WITH invoice_times AS (
    SELECT
        invoice_no,
        COUNT(DISTINCT invoice_date::date) AS date_count,
        MAX(invoice_date) - MIN(invoice_date) AS time_gap
    FROM public.raw_transactions
    GROUP BY invoice_no
    HAVING COUNT(DISTINCT invoice_date) > 1
)

SELECT
    COUNT(*) AS affected_invoices,
    COUNT(*) FILTER (
        WHERE date_count > 1
    ) AS invoices_across_dates,
    COUNT(*) FILTER (
        WHERE time_gap = INTERVAL '1 minute'
    ) AS one_minute_gap,
    MAX(time_gap) AS max_time_gap
FROM invoice_times;



-- Initial transaction classification

WITH classified AS (
    SELECT
        CASE
            WHEN invoice_no LIKE 'C%' THEN 'Cancellation'
            WHEN unit_price < 0 THEN 'Accounting adjustment'
            WHEN quantity < 0 THEN 'Negative quantity review'
            WHEN unit_price = 0 THEN 'Zero price review'
            WHEN quantity > 0 AND unit_price > 0
                THEN 'Sale candidate'
            ELSE 'Other review'
        END AS transaction_type
    FROM public.raw_transactions
)

SELECT
    transaction_type,
    COUNT(*) AS row_count
FROM classified
GROUP BY transaction_type
ORDER BY row_count DESC;



-- Check customer coverage in sale candidates

SELECT
    COUNT(*) AS candidate_rows,
    COUNT(DISTINCT invoice_no) AS candidate_invoices,
    COUNT(*) FILTER (
        WHERE customer_id IS NULL
    ) AS missing_customer_rows,
    COUNT(DISTINCT customer_id) AS identified_customers,
    SUM(quantity * unit_price) AS candidate_value_gbp,
    SUM(quantity * unit_price) FILTER (
        WHERE customer_id IS NULL
    ) AS value_without_customer_gbp
FROM public.raw_transactions
WHERE invoice_no NOT LIKE 'C%'
  AND quantity > 0
  AND unit_price > 0;



-- Review stock codes outside the usual product code pattern

SELECT
    stock_code,
    description,
    COUNT(*) AS line_count,
    SUM(quantity * unit_price) AS total_value
FROM public.raw_transactions
WHERE invoice_no NOT LIKE 'C%'
  AND quantity > 0
  AND unit_price > 0
  AND stock_code !~ '^[0-9]{5}[A-Z]?$'
GROUP BY stock_code, description
ORDER BY total_value DESC
LIMIT 30;


-- Review sale candidates by charge type

SELECT
    CASE
        WHEN UPPER(TRIM(stock_code)) IN ('DOT', 'POST', 'C2')
            THEN 'Shipping'
        WHEN UPPER(TRIM(stock_code)) = 'AMAZONFEE'
            THEN 'Platform fee'
        WHEN UPPER(TRIM(stock_code)) = 'B'
            THEN 'Accounting adjustment'
        WHEN UPPER(TRIM(stock_code)) = 'M'
            THEN 'Manual review'
        ELSE 'Other sale candidates'
    END AS charge_type,
    COUNT(*) AS line_count,
    SUM(quantity * unit_price) AS value_gbp
FROM public.raw_transactions
WHERE invoice_no NOT LIKE 'C%'
  AND quantity > 0
  AND unit_price > 0
GROUP BY 1
ORDER BY value_gbp DESC;
