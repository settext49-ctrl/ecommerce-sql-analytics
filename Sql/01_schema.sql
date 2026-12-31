-- 1. Create and select the database
CREATE DATABASE IF NOT EXISTS ecommerce_analytics;
USE ecommerce_analytics;

-- 2. Categories Table (Parent of Products)
CREATE TABLE Categories (
    product_category_name VARCHAR(100) PRIMARY KEY,
    product_category_name_english VARCHAR(100) NOT NULL
);

-- 3. Products Table (References Categories)
CREATE TABLE Products (
    product_id VARCHAR(50) PRIMARY KEY,
    product_category_name VARCHAR(100) NOT NULL,
    product_weight_g INT CHECK (product_weight_g >= 0),
    product_length_cm INT CHECK (product_length_cm >= 0),
    product_height_cm INT CHECK (product_height_cm >= 0),
    product_width_cm INT CHECK (product_width_cm >= 0),
    CONSTRAINT fk_products_category
        FOREIGN KEY (product_category_name)
        REFERENCES Categories(product_category_name)
);

-- 4. Customers Table (Parent of Orders)
CREATE TABLE Customers (
    customer_id VARCHAR(50) PRIMARY KEY,
    customer_unique_id VARCHAR(50) NOT NULL,
    customer_zip_code_prefix VARCHAR(10),
    customer_city VARCHAR(100),
    customer_state CHAR(2)
);

-- 5. Orders Table (References Customers)
CREATE TABLE Orders (
    order_id VARCHAR(50) PRIMARY KEY,
    customer_id VARCHAR(50) NOT NULL,
    order_status VARCHAR(30) NOT NULL,
    order_purchase_timestamp DATETIME NOT NULL,
    order_approved_at DATETIME NULL,
    order_delivered_carrier_date DATETIME NULL,
    order_delivered_customer_date DATETIME NULL,
    order_estimated_delivery_date DATETIME NULL,
    CONSTRAINT fk_orders_customer
        FOREIGN KEY (customer_id)
        REFERENCES Customers(customer_id)
);

-- 6. Order_Items Table (References Orders & Products)
CREATE TABLE Order_Items (
    order_id VARCHAR(50) NOT NULL,
    order_item_id INT NOT NULL,
    product_id VARCHAR(50) NOT NULL,
    seller_id VARCHAR(50),
    shipping_limit_date DATETIME,
    price DECIMAL(10, 2) NOT NULL CHECK (price > 0),
    freight_value DECIMAL(10, 2) NOT NULL CHECK (freight_value >= 0),
    PRIMARY KEY (order_id, order_item_id),
    CONSTRAINT fk_items_order
        FOREIGN KEY (order_id)
        REFERENCES Orders(order_id),
    CONSTRAINT fk_items_product
        FOREIGN KEY (product_id)
        REFERENCES Products(product_id)
);

-- 7. Payments Table (References Orders)
CREATE TABLE Payments (
    order_id VARCHAR(50) NOT NULL,
    payment_sequential INT NOT NULL,
    payment_type VARCHAR(30) NOT NULL,
    payment_installments INT NOT NULL CHECK (payment_installments >= 0),
    payment_value DECIMAL(10, 2) NOT NULL CHECK (payment_value >= 0),
    PRIMARY KEY (order_id, payment_sequential),
    CONSTRAINT fk_payments_order
        FOREIGN KEY (order_id)
        REFERENCES Orders(order_id)
);

-- 8. Returns Table (References Orders - populated in Phase 3)
CREATE TABLE Returns (
    return_id INT AUTO_INCREMENT PRIMARY KEY,
    order_id VARCHAR(50) NOT NULL,
    return_date DATETIME NOT NULL,
    return_reason VARCHAR(100) NOT NULL,
    refund_amount DECIMAL(10, 2) NOT NULL CHECK (refund_amount >= 0),
    return_status VARCHAR(30) NOT NULL DEFAULT 'Processed',
    CONSTRAINT fk_returns_order
        FOREIGN KEY (order_id)
        REFERENCES Orders(order_id)
);