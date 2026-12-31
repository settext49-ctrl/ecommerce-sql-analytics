USE ecommerce_analytics;

-- View 1: Monthly Revenue, Orders, AOV, and MoM Growth
CREATE OR REPLACE VIEW vw_monthly_revenue AS
WITH order_totals AS (
    SELECT
        o.order_id,
        DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS sales_month,
        SUM(oi.price + oi.freight_value) AS order_value
    FROM Orders o
    JOIN Order_Items oi ON o.order_id = oi.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY o.order_id, sales_month
),
monthly_agg AS (
    SELECT
        sales_month,
        COUNT(order_id) AS total_orders,
        ROUND(SUM(order_value), 2) AS total_revenue,
        ROUND(AVG(order_value), 2) AS avg_order_value
    FROM order_totals
    GROUP BY sales_month
)
SELECT
    sales_month,
    total_orders,
    total_revenue,
    avg_order_value,
    ROUND(
        (total_revenue - LAG(total_revenue) OVER (ORDER BY sales_month))
        / NULLIF(LAG(total_revenue) OVER (ORDER BY sales_month), 0) * 100,
        2
    ) AS mom_growth_pct
FROM monthly_agg;

-- View 2: Product Performance & Category Ranking
CREATE OR REPLACE VIEW vw_product_performance AS
SELECT
    p.product_id,
    c.product_category_name_english AS category,
    COUNT(oi.order_item_id) AS units_sold,
    ROUND(SUM(oi.price), 2) AS total_revenue,
    ROUND(AVG(oi.price), 2) AS avg_price,
    DENSE_RANK() OVER (
        PARTITION BY c.product_category_name_english
        ORDER BY SUM(oi.price) DESC
    ) AS category_rank
FROM Order_Items oi
JOIN Orders o ON oi.order_id = o.order_id
JOIN Products p ON oi.product_id = p.product_id
JOIN Categories c ON p.product_category_name = c.product_category_name
WHERE o.order_status NOT IN ('canceled', 'unavailable')
GROUP BY p.product_id, c.product_category_name_english;

-- View 3: Customer Retention (Repeat vs. One-Time)
CREATE OR REPLACE VIEW vw_customer_retention AS
SELECT
    c.customer_unique_id,
    MAX(c.customer_state) AS customer_state,
    COUNT(DISTINCT o.order_id) AS total_orders,
    ROUND(SUM(oi.price + oi.freight_value), 2) AS total_spent,
    CASE
        WHEN COUNT(DISTINCT o.order_id) > 1 THEN 'Repeat'
        ELSE 'One-Time'
    END AS customer_segment
FROM Customers c
JOIN Orders o ON c.customer_id = o.customer_id
JOIN Order_Items oi ON o.order_id = oi.order_id
WHERE o.order_status NOT IN ('canceled', 'unavailable')
GROUP BY c.customer_unique_id;

-- View 4: Return Analysis by Category
CREATE OR REPLACE VIEW vw_return_analysis AS
WITH order_categories AS (
    SELECT DISTINCT
        o.order_id,
        c.product_category_name_english AS category
    FROM Orders o
    JOIN Order_Items oi ON o.order_id = oi.order_id
    JOIN Products p ON oi.product_id = p.product_id
    JOIN Categories c ON p.product_category_name = c.product_category_name
    WHERE o.order_status = 'delivered'
)
SELECT
    oc.category,
    COUNT(DISTINCT oc.order_id) AS delivered_orders,
    COUNT(DISTINCT r.order_id) AS returned_orders,
    ROUND(
        COUNT(DISTINCT r.order_id) / NULLIF(COUNT(DISTINCT oc.order_id), 0) * 100,
        2
    ) AS return_rate_pct,
    ROUND(COALESCE(SUM(r.refund_amount), 0), 2) AS total_refund_amount
FROM order_categories oc
LEFT JOIN Returns r ON oc.order_id = r.order_id
GROUP BY oc.category;
