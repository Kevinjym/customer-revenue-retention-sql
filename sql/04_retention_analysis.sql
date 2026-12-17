-- Part 4: Monthly purchase retention by first observed purchase month.
-- December 2011 is incomplete, so the last reporting month is November.

WITH customer_activity AS (
    -- One row per identified customer per purchase month.
    SELECT DISTINCT
        customer_id,
        DATE_TRUNC('month', order_date)::date AS activity_month
    FROM public.v_sales_orders
    WHERE customer_id IS NOT NULL
      AND order_date < DATE '2011-12-01'
),
customer_cohorts AS (
    -- Each customer belongs to their first observed purchase month.
    SELECT
        customer_id,
        MIN(activity_month) AS cohort_month
    FROM customer_activity
    GROUP BY customer_id
),
cohort_sizes AS (
    SELECT
        cohort_month,
        COUNT(*) AS cohort_customers
    FROM customer_cohorts
    GROUP BY cohort_month
),
active_counts AS (
    SELECT
        c.cohort_month,
        a.activity_month,
        COUNT(*) AS active_customers
    FROM customer_cohorts c
    JOIN customer_activity a USING (customer_id)
    GROUP BY c.cohort_month, a.activity_month
),
cohort_calendar AS (
    -- Include only months observable for each cohort.
    SELECT
        s.cohort_month,
        s.cohort_customers,
        g.activity_month::date AS activity_month
    FROM cohort_sizes s
    CROSS JOIN LATERAL GENERATE_SERIES(
        s.cohort_month::timestamp,
        TIMESTAMP '2011-11-01',
        INTERVAL '1 month'
    ) AS g(activity_month)
)
SELECT
    c.cohort_month,
    c.activity_month,
    (
        12 * (
            EXTRACT(YEAR FROM c.activity_month)
            - EXTRACT(YEAR FROM c.cohort_month)
        )
        + EXTRACT(MONTH FROM c.activity_month)
        - EXTRACT(MONTH FROM c.cohort_month)
    )::integer AS months_since_first_purchase,
    c.cohort_customers,
    COALESCE(a.active_customers, 0) AS active_customers,
    ROUND(
        100.0 * COALESCE(a.active_customers, 0) / c.cohort_customers,
        2
    ) AS retention_rate_pct
FROM cohort_calendar c
LEFT JOIN active_counts a
    ON c.cohort_month = a.cohort_month
   AND c.activity_month = a.activity_month
ORDER BY c.cohort_month, c.activity_month;