
  
    

    create or replace table `gen-lang-client-0634138993`.`cymbal_pets_analytics`.`fct_customer_orders`
      
    partition by order_date
    cluster by business_channel, order_type, promo_code

    
    OPTIONS()
    as (
      

WITH orders_base AS (
  SELECT
    order_id,
    customer_id,
    order_date,
    order_month,
    order_type,
    business_channel,
    payment_method,
    promo_code,
    is_promo_order,
    store_id,
    shipping_address_city
  FROM `gen-lang-client-0634138993`.`cymbal_pets_analytics`.`stg_orders`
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
    COUNT(*) AS line_item_count,
    SUM(oi.quantity) AS total_units,
    ROUND(SUM(oi.price), 2) AS order_net_revenue,
    ROUND(SUM(COALESCE(p.list_price, 0.0) * oi.quantity), 2) AS order_gross_list_revenue,
    ROUND(SUM(COALESCE(p.unit_cost, 0.0) * oi.quantity), 2) AS order_cogs
  FROM `gen-lang-client-0634138993`.`cymbal_pets`.`order_items` AS oi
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
)

SELECT
  o.order_id,
  o.customer_id,
  o.order_date,
  o.order_month,
  o.order_type,
  o.business_channel,
  COALESCE(c.customer_type, 'Guest') AS customer_segment,
  COALESCE(c.loyalty_member, FALSE) AS is_loyalty_member,
  c.signup_date AS customer_signup_date,
  o.payment_method,
  o.promo_code,
  o.is_promo_order,
  o.store_id,
  o.shipping_address_city,
  COALESCE(ia.line_item_count, 0) AS line_item_count,
  COALESCE(ia.total_units, 0) AS total_units,
  COALESCE(ia.order_net_revenue, 0.0) AS order_net_revenue,
  COALESCE(ia.order_gross_list_revenue, 0.0) AS order_gross_list_revenue,
  COALESCE(ia.order_cogs, 0.0) AS order_cogs,
  ROUND(COALESCE(ia.order_net_revenue, 0.0) - COALESCE(ia.order_cogs, 0.0), 2) AS gross_margin,
  ROUND(
    COALESCE(ia.order_gross_list_revenue, 0.0) - COALESCE(ia.order_net_revenue, 0.0),
    2
  ) AS implied_discount_amount
FROM orders_base AS o
LEFT JOIN order_items_agg AS ia
  ON o.order_id = ia.order_id
LEFT JOIN cloudsql_customers AS c
  ON o.customer_id = c.customer_id
    );
  