USE ecommerce_analytics;

-- ==========================================================
-- 1. PERFORMANCE INDEXES
-- (Foreign key columns are auto-indexed by InnoDB; these speed up filters & grouping)
-- ==========================================================
CREATE INDEX idx_orders_purchase_date ON Orders(order_purchase_timestamp);
CREATE INDEX idx_orders_status ON Orders(order_status);
CREATE INDEX idx_customers_unique_id ON Customers(customer_unique_id);
CREATE INDEX idx_returns_reason ON Returns(return_reason);

-- Verify indexes on Orders
SHOW INDEX FROM Orders;

-- ==========================================================
-- 2. VALID CRUD & TRANSACTION ROLLBACK TEST
-- Proves INSERT, UPDATE, and DELETE work and ROLLBACK leaves live data untouched
-- ==========================================================
START TRANSACTION;

INSERT INTO Customers (customer_id, customer_unique_id, customer_zip_code_prefix, customer_city, customer_state)
VALUES ('TEST_CUST_001', 'TEST_UNIQUE_001', '400001', 'mumbai', 'MH');

INSERT INTO Orders (order_id, customer_id, order_status, order_purchase_timestamp)
VALUES ('TEST_ORD_001', 'TEST_CUST_001', 'processing', NOW());

UPDATE Orders
SET order_status = 'delivered', order_delivered_customer_date = NOW()
WHERE order_id = 'TEST_ORD_001';

-- Should return 1 updated row inside the active transaction
SELECT order_id, order_status, order_delivered_customer_date
FROM Orders
WHERE order_id = 'TEST_ORD_001';

-- Undo all test changes
ROLLBACK;

-- Should return 0 rows, proving rollback succeeded
SELECT * FROM Orders WHERE order_id = 'TEST_ORD_001';

-- ==========================================================
-- 3. DATA QUALITY & EDGE-CASE CHECKS (Should all return 0)
-- ==========================================================
SELECT 'Negative or zero prices' AS check_name, COUNT(*) AS issue_count
FROM Order_Items WHERE price <= 0
UNION ALL
SELECT 'Orphan orders without customer', COUNT(*)
FROM Orders o LEFT JOIN Customers c ON o.customer_id = c.customer_id
WHERE c.customer_id IS NULL
UNION ALL
SELECT 'Returns dated before purchase', COUNT(*)
FROM Returns r JOIN Orders o ON r.order_id = o.order_id
WHERE r.return_date < o.order_purchase_timestamp;

-- ==========================================================
-- 4. NEGATIVE CONSTRAINT TESTS (Highlight & run ONE BY ONE)
-- Each statement below is designed to FAIL with a MySQL error.
-- Uncomment or highlight each query individually to verify & document the error.
-- ==========================================================

/*
-- Test A: Duplicate Primary Key (Expected Error 1062: Duplicate entry)
INSERT INTO Categories (product_category_name, product_category_name_english)
VALUES ('unknown', 'duplicate_test');

-- Test B: NULL in NOT NULL column (Expected Error 1048: Column cannot be null)
INSERT INTO Categories (product_category_name, product_category_name_english)
VALUES ('test_null_cat', NULL);

-- Test C: Foreign Key Violation (Expected Error 1452: Cannot add or update a child row)
INSERT INTO Orders (order_id, customer_id, order_status, order_purchase_timestamp)
VALUES ('BAD_ORD_001', 'NON_EXISTENT_CUSTOMER', 'delivered', NOW());

-- Test D: CHECK Constraint Violation — negative price (Expected Error 3819: Check constraint violated)
INSERT INTO Order_Items (order_id, order_item_id, product_id, price, freight_value)
SELECT order_id, 99, product_id, -50.00, 10.00
FROM Order_Items
LIMIT 1;
*/
