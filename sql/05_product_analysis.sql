-- Part A: Top 20 product codes by gross merchandise sales.
WITH product_totals AS (
    SELECT
        stock_code,
        SUM(quantity) AS units_sold,
        COUNT(DISTINCT invoice_no) AS purchase_orders,
        COUNT(DISTINCT customer_id) AS identified_customers,
        SUM(line_value_gbp) AS sales_gbp
    FROM public.v_sales_lines
    GROUP BY stock_code
),
description_counts AS (
    SELECT
        stock_code,
        TRIM(description) AS product_description,
        COUNT(*) AS description_line_count
    FROM public.v_sales_lines
    WHERE NULLIF(TRIM(description), '') IS NOT NULL
    GROUP BY stock_code, TRIM(description)
),
product_labels AS (
    SELECT DISTINCT ON (stock_code)
        stock_code,
        product_description
    FROM description_counts
    ORDER BY stock_code, description_line_count DESC, product_description
)
SELECT
    ROW_NUMBER() OVER (
        ORDER BY p.sales_gbp DESC, p.stock_code
    ) AS sales_rank,
    p.stock_code,
    l.product_description,
    p.units_sold,
    p.purchase_orders,
    p.identified_customers,
    ROUND(p.sales_gbp, 2) AS gross_merchandise_sales_gbp,
    ROUND(
        100.0 * p.sales_gbp / NULLIF(SUM(p.sales_gbp) OVER (), 0),
        2
    ) AS share_of_total_sales_pct
FROM product_totals p
LEFT JOIN product_labels l USING (stock_code)
ORDER BY sales_rank
LIMIT 20;




-- Part B: Sales concentration among the top 10 and top 20 product codes.
WITH product_totals AS (
    SELECT
        stock_code,
        SUM(line_value_gbp) AS sales_gbp
    FROM public.v_sales_lines
    GROUP BY stock_code
),
ranked_products AS (
    SELECT
        sales_gbp,
        ROW_NUMBER() OVER (
            ORDER BY sales_gbp DESC, stock_code
        ) AS sales_rank
    FROM product_totals
)
SELECT
    COUNT(*) AS product_codes_sold,
    ROUND(SUM(sales_gbp), 2) AS total_merchandise_sales_gbp,
    ROUND(SUM(sales_gbp) FILTER (WHERE sales_rank <= 10), 2)
        AS top_10_sales_gbp,
    ROUND(
        100.0 * SUM(sales_gbp) FILTER (WHERE sales_rank <= 10)
        / NULLIF(SUM(sales_gbp), 0),
        2
    ) AS top_10_sales_share_pct,
    ROUND(SUM(sales_gbp) FILTER (WHERE sales_rank <= 20), 2)
        AS top_20_sales_gbp,
    ROUND(
        100.0 * SUM(sales_gbp) FILTER (WHERE sales_rank <= 20)
        / NULLIF(SUM(sales_gbp), 0),
        2
    ) AS top_20_sales_share_pct
FROM ranked_products;