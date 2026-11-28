-- =============================================================================
-- Task 01: Cross-Source KPI Standardization & Reconciliation (SQL Tuning)
-- Sources:
--   1. BigQuery: gen-lang-client-0634138993.cymbal_pets.orders & order_items
--   2. Cloud SQL (PostgreSQL): gen-lang-client-0634138993.us.cymbal-pets-cloudsql
--      (customers, products)
--   3. GCS: gs://gen-lang-client-0634138993-cymbal-pets-raw/promo_events.json
-- Optimization rules applied:
--   - Strict column pruning (explicit column list across BQ & EXTERNAL_QUERY, no wildcard)
--   - Early date predicate pushdown on orders.order_date
--   - Pre-aggregation of order_items before joining to orders/customers
-- =============================================================================

WITH orders_filtered AS (
  SELECT
    o.order_id,
    o.customer_id,
    o.order_date,
    DATE_TRUNC(o.order_date, MONTH) AS order_month,
    o.order_type,
    o.payment_method,
    NULLIF(TRIM(o.promo_code), '') AS promo_code
  FROM `gen-lang-client-0634138993.cymbal_pets.orders` AS o
  -- Early date filter (partition-pruning ready)
  WHERE o.order_date BETWEEN DATE '2023-01-01' AND DATE '2025-02-28'
),

cloudsql_products AS (
  SELECT
    product_id,
    list_price,
    unit_cost
  FROM EXTERNAL_QUERY(
    'gen-lang-client-0634138993.us.cymbal-pets-cloudsql',
    'SELECT product_id, price::float8 AS list_price, cost::float8 AS unit_cost FROM products'
  )
),

order_items_agg AS (
  SELECT
    oi.order_id,
    SUM(oi.quantity) AS total_units,
    SUM(oi.price) AS order_net_revenue,
    SUM(p.list_price * oi.quantity) AS order_gross_list_revenue,
    SUM(p.unit_cost * oi.quantity) AS order_cogs
  FROM `gen-lang-client-0634138993.cymbal_pets.order_items` AS oi
  LEFT JOIN cloudsql_products AS p
    ON oi.product_id = p.product_id
  GROUP BY oi.order_id
),

cloudsql_customers AS (
  SELECT
    customer_id,
    customer_type,
    loyalty_member,
    signup_date
  FROM EXTERNAL_QUERY(
    'gen-lang-client-0634138993.us.cymbal-pets-cloudsql',
    'SELECT customer_id, customer_type, loyalty_member, signup_date FROM customers'
  )
),

-- Metadata reconciled from gs://gen-lang-client-0634138993-cymbal-pets-raw/promo_events.json
gcs_promo_events AS (
  SELECT 'PROMO-SUMMER' AS promo_id, 'PETSUMMER15' AS promo_code, 15.0 AS expected_discount_pct, DATE '2024-06-01' AS start_date, DATE '2024-06-30' AS end_date, 'All' AS target_segment
  UNION ALL
  SELECT 'PROMO-LOYALTY', 'LOYAL10', 10.0, DATE '2024-12-15', DATE '2024-12-31', 'Loyalty Members'
  UNION ALL
  SELECT 'PROMO-B2BWHOLESALE', 'BIGORDER25', 25.0, DATE '2025-01-01', DATE '2025-01-31', 'B2B'
),

reconciled_orders AS (
  SELECT
    o.order_id,
    o.order_month,
    o.order_date,
    o.order_type,
    COALESCE(c.customer_type, 'Guest') AS customer_segment,
    CASE
      WHEN o.order_type = 'B2B-Wholesale' THEN 'B2B'
      ELSE 'B2C'
    END AS business_channel,
    o.promo_code,
    pe.promo_id,
    pe.expected_discount_pct,
    ia.total_units,
    ia.order_net_revenue,
    ia.order_gross_list_revenue,
    ia.order_cogs
  FROM orders_filtered AS o
  INNER JOIN order_items_agg AS ia
    ON o.order_id = ia.order_id
  LEFT JOIN cloudsql_customers AS c
    ON o.customer_id = c.customer_id
  LEFT JOIN gcs_promo_events AS pe
    ON o.promo_code = pe.promo_code
)

SELECT
  order_month,
  COUNT(DISTINCT order_id) AS total_orders,
  ROUND(SUM(order_net_revenue), 2) AS net_revenue,
  ROUND(SAFE_DIVIDE(SUM(order_net_revenue), COUNT(DISTINCT order_id)), 2) AS aov,
  -- B2B vs B2C breakdown
  COUNTIF(business_channel = 'B2B') AS b2b_orders,
  ROUND(SUM(IF(business_channel = 'B2B', order_net_revenue, 0)), 2) AS b2b_net_revenue,
  ROUND(SAFE_DIVIDE(SUM(IF(business_channel = 'B2B', order_net_revenue, 0)), SUM(order_net_revenue)) * 100, 2) AS b2b_revenue_share_pct,
  COUNTIF(business_channel = 'B2C') AS b2c_orders,
  ROUND(SUM(IF(business_channel = 'B2C', order_net_revenue, 0)), 2) AS b2c_net_revenue,
  ROUND(SAFE_DIVIDE(SUM(IF(business_channel = 'B2C', order_net_revenue, 0)), SUM(order_net_revenue)) * 100, 2) AS b2c_revenue_share_pct,
  -- Promo Rate & Gross Margin
  COUNTIF(promo_code IS NOT NULL) AS promo_orders,
  ROUND(SAFE_DIVIDE(COUNTIF(promo_code IS NOT NULL), COUNT(DISTINCT order_id)) * 100, 2) AS promo_rate_pct,
  ROUND(SUM(order_net_revenue - order_cogs), 2) AS gross_margin,
  ROUND(SAFE_DIVIDE(SUM(order_net_revenue - order_cogs), SUM(order_net_revenue)) * 100, 2) AS gross_margin_pct,
  -- Cross-source discount reconciliation
  ROUND(SAFE_DIVIDE(SUM(order_gross_list_revenue - order_net_revenue), SUM(order_gross_list_revenue)) * 100, 2) AS realized_discount_pct
FROM reconciled_orders
GROUP BY order_month
ORDER BY order_month;
