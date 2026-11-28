USE ecommerce_analysis;

DESCRIBE transactions;

SELECT * 
FROM transactions;

# Jumlah baris, pelanggan, produk, kategori, dan rentang tanggal
SELECT
    COUNT(*) AS total_transaction_records,
    COUNT(DISTINCT Cust_ID) AS total_customers,
    COUNT(DISTINCT `Product_ID`) AS total_products,
    COUNT(DISTINCT Category) AS total_categories,
    MIN(Trx_Date) AS first_transaction_date,
    MAX(Trx_Date) AS last_transaction_date
FROM transactions;

# CUSTOMER PURCHASE FREQUENCY
# Frekuensi catatan transaksi untuk setiap pelanggan
SELECT
    Cust_ID,
    COUNT(*) AS transaction_count
FROM transactions
GROUP BY Cust_ID
ORDER BY transaction_count DESC;


# REPEAT CUSTOMER VS ONE-TIME CUSTOMER (memiliki minimal 2 catatan transaksi )
WITH customer_frequency AS (
    SELECT
        Cust_ID,
        COUNT(*) AS transaction_count
    FROM transactions
    GROUP BY Cust_ID
)
SELECT
    CASE
        WHEN transaction_count >= 2 THEN 'Repeat Customer'
        ELSE 'One-Time Customer'
    END AS customer_type,
    COUNT(*) AS total_customers,
    ROUND(
        COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (),
        2
    ) AS percentage
FROM customer_frequency
GROUP BY customer_type
ORDER BY
    CASE customer_type
        WHEN 'Repeat Customer' THEN 1
        ELSE 2
    END;

# MONTHLY CUSTOMER ACTIVITY
# Pelanggan aktif, pelanggan baru, dan pelanggan yang kembali
WITH prepared AS (
    SELECT
        Cust_ID,
        Trx_Date AS transaction_date,
        DATE_FORMAT(
            Trx_Date, '%Y-%m'
        ) AS transaction_month
    FROM transactions
),
first_purchase AS (
    SELECT
        Cust_ID,
        MIN(transaction_date) AS first_purchase_date
    FROM prepared
    GROUP BY Cust_ID
)
SELECT
    p.transaction_month,
    COUNT(*) AS total_transaction_records,
    COUNT(DISTINCT p.Cust_ID) AS active_customers,
    COUNT(DISTINCT CASE
        WHEN DATE_FORMAT(f.first_purchase_date, '%Y-%m') =
             p.transaction_month
        THEN p.Cust_ID
    END) AS new_customers,
    COUNT(DISTINCT CASE
        WHEN DATE_FORMAT(f.first_purchase_date, '%Y-%m') <
             p.transaction_month
        THEN p.Cust_ID
    END) AS returning_customers
FROM prepared p
JOIN first_purchase f
    ON p.Cust_ID = f.Cust_ID
GROUP BY p.transaction_month
ORDER BY p.transaction_month;

# JUNE COHORT RETENTION: JUNI KE JULI
# Retention = pelanggan aktif di Juni yang juga bertransaksi di Juli
WITH customer_month AS (
    SELECT DISTINCT
        Cust_ID,
        DATE_FORMAT(
            Trx_Date, '%Y-%m'
        ) AS transaction_month
    FROM transactions
),
june_customers AS (
    SELECT Cust_ID
    FROM customer_month
    WHERE transaction_month = '2022-06'
),
july_returning AS (
    SELECT DISTINCT Cust_ID
    FROM customer_month
    WHERE transaction_month = '2022-07'
)
SELECT
    COUNT(*) AS june_cohort_customers,
    COUNT(j.Cust_ID) AS customers_returned_in_july,
    COUNT(*) - COUNT(j.Cust_ID) AS customers_not_returned_in_july,
    ROUND(
        COUNT(j.Cust_ID) * 100.0 / NULLIF(COUNT(*), 0),
        2
    ) AS june_to_july_retention_rate
FROM june_customers c
LEFT JOIN july_returning j
    ON c.Cust_ID = j.Cust_ID;

# REPEAT PURCHASE BY CATEGORY
# Menghitung pelanggan yang membeli kategori yang sama >= 2 kali
WITH customer_category AS (
    SELECT
        Cust_ID,
        Category,
        COUNT(*) AS category_transaction_count
    FROM transactions
    GROUP BY Cust_ID, Category
),
category_summary AS (
    SELECT
        Category,
        COUNT(*) AS customers_in_category,
        SUM(CASE
            WHEN category_transaction_count >= 2 THEN 1
            ELSE 0
        END) AS repeat_customers_in_category
    FROM customer_category
    GROUP BY Category
)
SELECT
    Category,
    customers_in_category,
    repeat_customers_in_category,
    ROUND(
        repeat_customers_in_category * 100.0 /
        NULLIF(customers_in_category, 0),
        2
    ) AS category_repeat_customer_rate
FROM category_summary
ORDER BY repeat_customers_in_category DESC, customers_in_category DESC;

# REPEAT PURCHASE BY PRODUCT
#  Menghitung pelanggan yang membeli produk yang sama >= 2 kali
WITH customer_product AS (
    SELECT
        Cust_ID,
        `Product_ID`,
        `Product_Name`,
        COUNT(*) AS product_transaction_count
    FROM transactions
    GROUP BY Cust_ID, `Product_ID`, `Product_Name`
),
product_summary AS (
    SELECT
        `Product_ID`,
        `Product_Name`,
        COUNT(*) AS customers_for_product,
        SUM(CASE
            WHEN product_transaction_count >= 2 THEN 1
            ELSE 0
        END) AS repeat_customers_for_product
    FROM customer_product
    GROUP BY `Product_ID`, `Product_Name`
)
SELECT
    `Product_ID`,
    `Product_Name`,
    customers_for_product,
    repeat_customers_for_product,
    ROUND(
        repeat_customers_for_product * 100.0 /
        NULLIF(customers_for_product, 0),
        2
    ) AS product_repeat_customer_rate
FROM product_summary
ORDER BY repeat_customers_for_product DESC, customers_for_product DESC
LIMIT 20;

# REPEAT PURCHASE RATE BY AGE GROUP
# Kelompok usia dihitung dari usia pelanggan
WITH customer_behavior AS (
    SELECT
        Cust_ID,
        MAX(Age) AS age,
        COUNT(*) AS transaction_count
    FROM transactions
    GROUP BY Cust_ID
),
customer_age_group AS (
    SELECT
        Cust_ID,
        transaction_count,
        CASE
            WHEN age BETWEEN 18 AND 24 THEN '18-24'
            WHEN age BETWEEN 25 AND 34 THEN '25-34'
            WHEN age BETWEEN 35 AND 44 THEN '35-44'
            WHEN age BETWEEN 45 AND 60 THEN '45-60'
            ELSE 'Other'
        END AS age_group
    FROM customer_behavior
)
SELECT
    age_group,
    COUNT(*) AS total_customers,
    SUM(CASE WHEN transaction_count >= 2 THEN 1 ELSE 0 END)
        AS repeat_customers,
    ROUND(
        SUM(CASE WHEN transaction_count >= 2 THEN 1 ELSE 0 END)
        * 100.0 / NULLIF(COUNT(*), 0),
        2
    ) AS repeat_customer_rate
FROM customer_age_group
GROUP BY age_group
ORDER BY
    CASE age_group
        WHEN '18-24' THEN 1
        WHEN '25-34' THEN 2
        WHEN '35-44' THEN 3
        WHEN '45-60' THEN 4
        ELSE 5
    END;

# REPEAT PURCHASE RATE BY GENDER
WITH customer_behavior AS (
    SELECT
        Cust_ID,
        MAX(Gender) AS gender,
        COUNT(*) AS transaction_count
    FROM transactions
    GROUP BY Cust_ID
)
SELECT
    gender,
    COUNT(*) AS total_customers,
    SUM(CASE WHEN transaction_count >= 2 THEN 1 ELSE 0 END)
        AS repeat_customers,
    ROUND(
        SUM(CASE WHEN transaction_count >= 2 THEN 1 ELSE 0 END)
        * 100.0 / NULLIF(COUNT(*), 0),
        2
    ) AS repeat_customer_rate,
    ROUND(AVG(transaction_count), 2) AS average_transactions_per_customer
FROM customer_behavior
GROUP BY gender
ORDER BY repeat_customer_rate DESC;

# CUSTOMER BEHAVIOR BY CITY / AREA
WITH customer_behavior AS (
    SELECT
        Cust_ID,
        MAX(AREA) AS area,
        COUNT(*) AS transaction_count
    FROM transactions
    GROUP BY Cust_ID
)
SELECT
    area,
    COUNT(*) AS total_customers,
    SUM(transaction_count) AS total_transaction_records,
    ROUND(AVG(transaction_count), 2) AS average_transactions_per_customer,
    SUM(CASE WHEN transaction_count >= 2 THEN 1 ELSE 0 END)
        AS repeat_customers,
    ROUND(
        SUM(CASE WHEN transaction_count >= 2 THEN 1 ELSE 0 END)
        * 100.0 / NULLIF(COUNT(*), 0),
        2
    ) AS repeat_customer_rate
FROM customer_behavior
GROUP BY area
ORDER BY total_customers DESC;

# TOP CATEGORIES BY TRANSACTION RECORDS
SELECT
    Category,
    COUNT(*) AS total_transaction_records,
    COUNT(DISTINCT Cust_ID) AS unique_customers,
    ROUND(
        COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (),
        2
    ) AS transaction_share_percentage
FROM transactions
GROUP BY Category
ORDER BY total_transaction_records DESC;

# WEEKLY TRANSACTION TREND
SELECT
    YEARWEEK(
        Trx_Date, 1
    ) AS year_week,
    MIN(
        Trx_Date
    ) AS first_date_in_week,
    COUNT(*) AS total_transaction_records,
    COUNT(DISTINCT Cust_ID) AS active_customers
FROM transactions
GROUP BY YEARWEEK(
    Trx_Date, 1
)
ORDER BY year_week;







