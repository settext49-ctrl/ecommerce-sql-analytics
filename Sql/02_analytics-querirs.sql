USE ecommerce_analytics;

-- ==========================================================
-- 1. MONTHLY REVENUE, ORDER VOLUME, RUNNING TOTAL & MoM GROWTH
-- Concepts: Multi-table JOIN, CTE, Aggregations, Window Functions (LAG, SUM OVER)
-- ==========================================================
WITH monthly_sales AS (
    SELECT
        DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS sales_month,
        COUNT(DISTINCT o.order_id) AS total_orders,
        ROUND(SUM(oi.price + oi.freight_value), 2) AS total_revenue
    FROM Orders o
    JOIN Order_Items oi ON o.order_id = oi.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY sales_month
)
SELECT
    sales_month,
    total_orders,
    total_revenue,
    ROUND(SUM(total_revenue) OVER (ORDER BY sales_month), 2) AS cumulative_revenue,
    LAG(total_revenue) OVER (ORDER BY sales_month) AS prev_month_revenue,
    ROUND(
        (total_revenue - LAG(total_revenue) OVER (ORDER BY sales_month))
        / NULLIF(LAG(total_revenue) OVER (ORDER BY sales_month), 0) * 100,
        2
    ) AS mom_growth_pct
FROM monthly_sales
ORDER BY sales_month;

-- ==========================================================
-- 2A. TOP 10 PRODUCTS OVERALL BY REVENUE
-- Concepts: Multi-table JOIN, Aggregations
-- ==========================================================
SELECT
    p.product_id,
    c.product_category_name_english AS category,
    COUNT(oi.order_item_id) AS units_sold,
    ROUND(SUM(oi.price), 2) AS product_revenue,
    ROUND(AVG(oi.price), 2) AS avg_unit_price
FROM Order_Items oi
JOIN Orders o ON oi.order_id = o.order_id
JOIN Products p ON oi.product_id = p.product_id
JOIN Categories c ON p.product_category_name = c.product_category_name
WHERE o.order_status NOT IN ('canceled', 'unavailable')
GROUP BY p.product_id, c.product_category_name_english
ORDER BY product_revenue DESC
LIMIT 10;

-- ==========================================================
-- 2B. TOP 3 PRODUCTS PER CATEGORY
-- Concepts: CTE, Window Function (DENSE_RANK PARTITION BY)
-- ==========================================================
WITH product_sales AS (
    SELECT
        c.product_category_name_english AS category,
        p.product_id,
        COUNT(oi.order_item_id) AS units_sold,
        ROUND(SUM(oi.price), 2) AS product_revenue,
        DENSE_RANK() OVER (
            PARTITION BY c.product_category_name_english
            ORDER BY SUM(oi.price) DESC
        ) AS category_rank
    FROM Order_Items oi
    JOIN Orders o ON oi.order_id = o.order_id
    JOIN Products p ON oi.product_id = p.product_id
    JOIN Categories c ON p.product_category_name = c.product_category_name
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY c.product_category_name_english, p.product_id
)
SELECT category, category_rank, product_id, units_sold, product_revenue
FROM product_sales
WHERE category_rank <= 3
ORDER BY category, category_rank;

-- ==========================================================
-- 3A. REPEAT CUSTOMER RATE SUMMARY
-- Note: Uses customer_unique_id (actual person), not customer_id (per order)
-- Concepts: CTE, Conditional Aggregation
-- ==========================================================
WITH customer_orders AS (
    SELECT
        c.customer_unique_id,
        COUNT(DISTINCT o.order_id) AS order_count
    FROM Customers c
    JOIN Orders o ON c.customer_id = o.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY c.customer_unique_id
)
SELECT
    COUNT(*) AS total_unique_customers,
    SUM(CASE WHEN order_count > 1 THEN 1 ELSE 0 END) AS repeat_customers,
    SUM(CASE WHEN order_count = 1 THEN 1 ELSE 0 END) AS one_time_customers,
    ROUND(
        SUM(CASE WHEN order_count > 1 THEN 1 ELSE 0 END) / COUNT(*) * 100,
        2
    ) AS repeat_customer_rate_pct
FROM customer_orders;

-- ==========================================================
-- 3B. TOP 15 REPEAT CUSTOMERS BY TOTAL SPEND
-- Concepts: Multi-table JOIN, HAVING Filter
-- ==========================================================
SELECT
    c.customer_unique_id,
    MAX(c.customer_state) AS state,
    COUNT(DISTINCT o.order_id) AS total_orders,
    ROUND(SUM(oi.price + oi.freight_value), 2) AS total_spent,
    MIN(o.order_purchase_timestamp) AS first_order_date,
    MAX(o.order_purchase_timestamp) AS last_order_date
FROM Customers c
JOIN Orders o ON c.customer_id = o.customer_id
JOIN Order_Items oi ON o.order_id = oi.order_id
WHERE o.order_status NOT IN ('canceled', 'unavailable')
GROUP BY c.customer_unique_id
HAVING COUNT(DISTINCT o.order_id) > 1
ORDER BY total_spent DESC
LIMIT 15;

-- ==========================================================
-- 4. AVERAGE ORDER VALUE (AOV) — OVERALL & BY MONTH
-- Concepts: Order-level CTE (prevents item fan-out), Aggregation
-- ==========================================================
WITH order_totals AS (
    SELECT
        o.order_id,
        DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS sales_month,
        SUM(oi.price + oi.freight_value) AS order_value
    FROM Orders o
    JOIN Order_Items oi ON o.order_id = oi.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY o.order_id, sales_month
)
SELECT
    sales_month,
    COUNT(order_id) AS total_orders,
    ROUND(SUM(order_value), 2) AS total_revenue,
    ROUND(AVG(order_value), 2) AS avg_order_value
FROM order_totals
GROUP BY sales_month
ORDER BY sales_month;

-- Overall AOV (single KPI value for Power BI validation)
SELECT
    ROUND(AVG(order_value), 2) AS overall_aov
FROM (
    SELECT
        o.order_id,
        SUM(oi.price + oi.freight_value) AS order_value
    FROM Orders o
    JOIN Order_Items oi ON o.order_id = oi.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY o.order_id
) AS order_summary;

-- ==========================================================
-- 5A. RETURN-RATE ANALYSIS BY PRODUCT CATEGORY
-- Concepts: LEFT JOIN, Multi-table JOIN, Conditional Counting
-- ==========================================================
SELECT
    c.product_category_name_english AS category,
    COUNT(DISTINCT o.order_id) AS delivered_orders,
    COUNT(DISTINCT r.order_id) AS returned_orders,
    ROUND(
        COUNT(DISTINCT r.order_id) / NULLIF(COUNT(DISTINCT o.order_id), 0) * 100,
        2
    ) AS return_rate_pct,
    ROUND(COALESCE(SUM(DISTINCT r.refund_amount), 0), 2) AS total_refund_amount
FROM Orders o
JOIN Order_Items oi ON o.order_id = oi.order_id
JOIN Products p ON oi.product_id = p.product_id
JOIN Categories c ON p.product_category_name = c.product_category_name
LEFT JOIN Returns r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.product_category_name_english
HAVING delivered_orders >= 50
ORDER BY return_rate_pct DESC;

-- ==========================================================
-- 5B. RETURNS BREAKDOWN BY REASON
-- Concepts: Aggregation, Window Function (SUM OVER)
-- ==========================================================
SELECT
    return_reason,
    COUNT(*) AS total_returns,
    ROUND(COUNT(*) / SUM(COUNT(*)) OVER () * 100, 2) AS share_of_returns_pct,
    ROUND(SUM(refund_amount), 2) AS total_refund_amount,
    ROUND(AVG(refund_amount), 2) AS avg_refund_amount
FROM Returns
GROUP BY return_reason
ORDER BY total_returns DESC;
