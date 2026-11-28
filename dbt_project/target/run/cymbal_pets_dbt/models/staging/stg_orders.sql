

  create or replace view `gen-lang-client-0634138993`.`cymbal_pets_analytics`.`stg_orders`
  OPTIONS()
  as 

-- Staging view for orders: strict column pruning, promo_code trimming, channel classification
SELECT
  order_id,
  customer_id,
  order_date,
  DATE_TRUNC(order_date, MONTH) AS order_month,
  order_type,
  CASE
    WHEN order_type = 'B2B-Wholesale' THEN 'B2B'
    ELSE 'B2C'
  END AS business_channel,
  payment_method,
  NULLIF(TRIM(promo_code), '') AS promo_code,
  CASE
    WHEN NULLIF(TRIM(promo_code), '') IS NOT NULL THEN TRUE
    ELSE FALSE
  END AS is_promo_order,
  store_id,
  shipping_address_city
FROM `gen-lang-client-0634138993`.`cymbal_pets`.`orders`
WHERE order_date BETWEEN DATE '2023-01-01' AND DATE '2025-02-28';

