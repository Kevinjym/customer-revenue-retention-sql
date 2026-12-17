WITH monthly AS (
    SELECT
        DATE_TRUNC('month', order_date)::date AS sales_month,
        COUNT(*) AS purchase_orders,
        COUNT(DISTINCT customer_id) AS identified_customers,
        SUM(merchandise_sales_gbp) AS sales_gbp
    FROM public.v_sales_orders
    GROUP BY 1
),
calendar AS (
    SELECT GENERATE_SERIES(
        DATE '2010-12-01',
        DATE '2011-12-01',
        INTERVAL '1 month'
    )::date AS sales_month
),
monthly_complete AS (
    SELECT
        c.sales_month,
        COALESCE(m.purchase_orders, 0) AS purchase_orders,
        COALESCE(m.identified_customers, 0) AS identified_customers,
        COALESCE(m.sales_gbp, 0) AS sales_gbp,
        c.sales_month < DATE '2011-12-01' AS is_complete_month
    FROM calendar c
    LEFT JOIN monthly m USING (sales_month)
),
with_previous AS (
    SELECT
        *,
        LAG(sales_gbp) OVER (
            ORDER BY sales_month
        ) AS previous_month_sales_gbp
    FROM monthly_complete
)
SELECT
    sales_month,
    is_complete_month,
    purchase_orders,
    identified_customers,
    ROUND(sales_gbp, 2) AS gross_merchandise_sales_gbp,
    ROUND(
        sales_gbp / NULLIF(purchase_orders, 0),
        2
    ) AS merchandise_aov_gbp,
    CASE
        WHEN is_complete_month THEN
            ROUND(
                100.0 * (sales_gbp - previous_month_sales_gbp)
                / NULLIF(previous_month_sales_gbp, 0),
                2
            )
        ELSE NULL
    END AS revenue_growth_pct,
    ROUND(
        SUM(sales_gbp) OVER (
            ORDER BY sales_month
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ),
        2
    ) AS cumulative_sales_gbp
FROM with_previous
ORDER BY sales_month;




--- Part B

WITH customer_summary AS (
    SELECT
        customer_id,
        COUNT(*) AS purchase_orders,
        SUM(merchandise_sales_gbp) AS sales_gbp
    FROM public.v_sales_orders
    WHERE customer_id IS NOT NULL
    GROUP BY customer_id
)
SELECT
    COUNT(*) AS purchasing_customers,

    COUNT(*) FILTER (
        WHERE purchase_orders = 1
    ) AS one_time_customers,

    COUNT(*) FILTER (
        WHERE purchase_orders >= 2
    ) AS repeat_customers,

    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE purchase_orders >= 2
        ) / NULLIF(COUNT(*), 0),
        2
    ) AS repeat_purchase_rate_pct,

    SUM(purchase_orders) AS identified_purchase_orders,

    ROUND(
        AVG(purchase_orders),
        2
    ) AS orders_per_customer,

    ROUND(
        SUM(sales_gbp),
        2
    ) AS identified_customer_sales_gbp,

    ROUND(
        AVG(sales_gbp),
        2
    ) AS observed_sales_per_customer_gbp,

    ROUND(
        SUM(sales_gbp) FILTER (
            WHERE purchase_orders >= 2
        ),
        2
    ) AS repeat_customer_sales_gbp,

    ROUND(
        100.0 * SUM(sales_gbp) FILTER (
            WHERE purchase_orders >= 2
        ) / NULLIF(SUM(sales_gbp), 0),
        2
    ) AS repeat_customer_sales_share_pct
FROM customer_summary;


-- Part C: Sales concentration among identified customers.
WITH customer_sales AS (
    SELECT
        customer_id,
        SUM(merchandise_sales_gbp) AS sales_gbp
    FROM public.v_sales_orders
    WHERE customer_id IS NOT NULL
    GROUP BY customer_id
),
ranked_customers AS (
    SELECT
        sales_gbp,
        ROW_NUMBER() OVER (
            ORDER BY sales_gbp DESC, customer_id
        ) AS sales_rank,
        CEIL(0.10 * COUNT(*) OVER ())::integer AS top_10_pct_cutoff
    FROM customer_sales
)
SELECT
    COUNT(*) AS identified_customers,
    ROUND(SUM(sales_gbp), 2) AS identified_customer_sales_gbp,
    ROUND(SUM(sales_gbp) FILTER (WHERE sales_rank <= 10), 2)
        AS top_10_customers_sales_gbp,
    ROUND(
        100.0 * SUM(sales_gbp) FILTER (WHERE sales_rank <= 10)
        / NULLIF(SUM(sales_gbp), 0),
        2
    ) AS top_10_customers_sales_share_pct,
    COUNT(*) FILTER (WHERE sales_rank <= top_10_pct_cutoff)
        AS top_10_pct_customer_count,
    ROUND(SUM(sales_gbp) FILTER (WHERE sales_rank <= top_10_pct_cutoff), 2)
        AS top_10_pct_customers_sales_gbp,
    ROUND(
        100.0 * SUM(sales_gbp) FILTER (WHERE sales_rank <= top_10_pct_cutoff)
        / NULLIF(SUM(sales_gbp), 0),
        2
    ) AS top_10_pct_customers_sales_share_pct
FROM ranked_customers;



-- Part D: Gross merchandise sales by recorded country.
WITH country_sales AS (
    SELECT
        COALESCE(NULLIF(TRIM(country), ''), 'Unknown') AS country,
        SUM(line_value_gbp) AS sales_gbp
    FROM public.v_sales_lines
    GROUP BY 1
)
SELECT
    country,
    ROUND(sales_gbp, 2) AS gross_merchandise_sales_gbp,
    ROUND(
        100.0 * sales_gbp / NULLIF(SUM(sales_gbp) OVER (), 0),
        2
    ) AS share_of_total_sales_pct
FROM country_sales
ORDER BY sales_gbp DESC, country;