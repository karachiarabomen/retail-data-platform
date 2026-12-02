-- ============================================================================
-- 1. What is the monthly revenue, and how does it compare with the previous month?
-- ============================================================================
WITH monthly_revenue AS (
    SELECT
        DATE_TRUNC('month', d.full_date)::date AS sales_month,
        SUM(f.net_revenue) AS total_revenue
    FROM analytics.fact_order_items f
    JOIN analytics.dim_date d
        ON f.order_date_sk = d.date_sk
    WHERE f.order_status NOT IN ('cancelled', 'refunded')
    GROUP BY 1
)
    SELECT
    sales_month,
    total_revenue,
    LAG(total_revenue) OVER (ORDER BY sales_month) AS prev_month_revenue,
    ROUND(
        ((total_revenue - LAG(total_revenue) OVER (ORDER BY sales_month)) /
        NULLIF(LAG(total_revenue) OVER (ORDER BY sales_month), 0)) * 100,
        2
    ) AS mom_growth_pct
FROM monthly_revenue
ORDER BY sales_month;
-- Interpretation: [Add your 1-line summary after running, e.g., Revenue peaked in <Month> at $<Amount>, showing a <X>% MoM change.]


-- ============================================================================
-- 2. What are the top 5 products by revenue within each category?
-- ============================================================================
WITH product_revenue AS (
    SELECT
        p.category_name,
        p.product_name,
        SUM(f.net_revenue) AS total_revenue,
        DENSE_RANK() OVER (
            PARTITION BY p.category_name
            ORDER BY SUM(f.net_revenue) DESC
        ) AS category_rank
    FROM analytics.fact_order_items f
    JOIN analytics.dim_product p
        ON f.product_sk = p.product_sk
    WHERE f.order_status NOT IN ('cancelled', 'refunded')
    GROUP BY 1, 2
)
SELECT
    category_name,
    product_name,
    total_revenue,
    category_rank
FROM product_revenue
WHERE category_rank <= 5
ORDER BY category_name, category_rank;
-- Interpretation: [Add your 1-line summary after running, e.g., <Product> is the top revenue generator in <Category>, leading all products across categories.]


-- ============================================================================
-- 3. What is each customer's lifetime value, and which tier (Gold, Silver, Bronze) are they in?
-- ============================================================================
WITH customer_ltv AS (
    SELECT
        c.customer_id,
        c.full_name,
        COALESCE(SUM(f.net_revenue), 0) AS lifetime_value
    FROM analytics.dim_customer c
    LEFT JOIN analytics.fact_order_items f
        ON c.customer_sk = f.customer_sk
        AND f.order_status NOT IN ('cancelled', 'refunded')
    GROUP BY 1, 2
)
SELECT
    customer_id,
    full_name,
    lifetime_value,
    CASE
        WHEN lifetime_value >= 1000 THEN 'Gold'
        WHEN lifetime_value >= 250 THEN 'Silver'
        ELSE 'Bronze'
    END AS customer_tier
FROM customer_ltv
ORDER BY lifetime_value DESC;
-- Interpretation: [Add your 1-line summary after running, e.g., Gold-tier customers (>= $1,000 LTV) account for the highest spend, led by <Customer> at $<Amount>.]

-- ============================================================================
-- 4. What is the payment success rate by payment method?
-- ============================================================================
WITH order_payments AS (
    SELECT DISTINCT
        order_id,
        payment_method,
        payment_status
    FROM analytics.fact_order_items
    WHERE payment_method IS NOT NULL
)
SELECT
    payment_method,
    COUNT(*) AS total_orders,
    SUM(CASE WHEN payment_status = 'successful' THEN 1 ELSE 0 END) AS successful_payments,
    ROUND(
        100.0 * SUM(CASE WHEN payment_status = 'successful' THEN 1 ELSE 0 END) / COUNT(*),
        2
    ) AS success_rate_pct
FROM order_payments
GROUP BY 1
ORDER BY success_rate_pct DESC;

-- ============================================================================
-- 5. How many customers are new versus returning each month?
-- ============================================================================
WITH customer_first_order AS (
    SELECT
        f.customer_sk,
        MIN(DATE_TRUNC('month', d.full_date)::date) AS first_order_month
    FROM analytics.fact_order_items f
    JOIN analytics.dim_date d
        ON f.order_date_sk = d.date_sk
    WHERE f.order_status NOT IN ('cancelled', 'refunded')
    GROUP BY 1
),
monthly_active_customers AS (
    SELECT DISTINCT
        DATE_TRUNC('month', d.full_date)::date AS order_month,
        f.customer_sk
    FROM analytics.fact_order_items f
    JOIN analytics.dim_date d
        ON f.order_date_sk = d.date_sk
    WHERE f.order_status NOT IN ('cancelled', 'refunded')
)
SELECT
    m.order_month,
    COUNT(CASE WHEN m.order_month = c.first_order_month THEN 1 END) AS new_customers,
    COUNT(CASE WHEN m.order_month > c.first_order_month THEN 1 END) AS returning_customers
FROM monthly_active_customers m
JOIN customer_first_order c
    ON m.customer_sk = c.customer_sk
GROUP BY 1
ORDER BY 1;
-- Interpretation: [Add your 1-line summary after running, e.g., New customer acquisition peaked in <Month>, while repeat customer orders grew steadily in later months.]
