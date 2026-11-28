-- =============================================================================
-- Task 04: 30-Day Revenue Forecast (AI.FORECAST) — 2 Scenarios Comparison
-- Source: Partitioned & clustered dbt mart `cymbal_pets_analytics.fct_customer_orders`
-- Scenarios:
--   1. baseline_all_channels: All channels (includes Jan 2025 B2B BIGORDER25 spike)
--   2. b2c_core_ex_b2b_promo: B2C organic core (excludes B2B-Wholesale promo distortion)
-- Confidence Level: 95% (outputs prediction_interval_lower_bound & upper_bound)
-- =============================================================================

WITH daily_all_channels AS (
  SELECT
    order_date AS dt,
    SUM(order_net_revenue) AS daily_net_revenue
  FROM `gen-lang-client-0634138993.cymbal_pets_analytics.fct_customer_orders`
  WHERE order_date BETWEEN DATE '2023-01-02' AND DATE '2025-02-16'
  GROUP BY order_date
),

daily_b2c_core AS (
  SELECT
    order_date AS dt,
    SUM(order_net_revenue) AS daily_net_revenue
  FROM `gen-lang-client-0634138993.cymbal_pets_analytics.fct_customer_orders`
  WHERE order_date BETWEEN DATE '2023-01-02' AND DATE '2025-02-16'
    AND business_channel = 'B2C'
  GROUP BY order_date
),

forecast_all AS (
  SELECT
    'baseline_all_channels' AS scenario,
    DATE(forecast_timestamp) AS forecast_date,
    ROUND(forecast_value, 2) AS forecast_net_revenue,
    confidence_level,
    ROUND(prediction_interval_lower_bound, 2) AS lower_bound_95,
    ROUND(prediction_interval_upper_bound, 2) AS upper_bound_95
  FROM AI.FORECAST(
    TABLE daily_all_channels,
    timestamp_col => 'dt',
    data_col => 'daily_net_revenue',
    horizon => 30,
    confidence_level => 0.95
  )
),

forecast_b2c AS (
  SELECT
    'b2c_core_ex_b2b_promo' AS scenario,
    DATE(forecast_timestamp) AS forecast_date,
    ROUND(forecast_value, 2) AS forecast_net_revenue,
    confidence_level,
    ROUND(prediction_interval_lower_bound, 2) AS lower_bound_95,
    ROUND(prediction_interval_upper_bound, 2) AS upper_bound_95
  FROM AI.FORECAST(
    TABLE daily_b2c_core,
    timestamp_col => 'dt',
    data_col => 'daily_net_revenue',
    horizon => 30,
    confidence_level => 0.95
  )
)

SELECT
  scenario,
  forecast_date,
  forecast_net_revenue,
  confidence_level,
  lower_bound_95,
  upper_bound_95
FROM forecast_all
UNION ALL
SELECT
  scenario,
  forecast_date,
  forecast_net_revenue,
  confidence_level,
  lower_bound_95,
  upper_bound_95
FROM forecast_b2c
ORDER BY scenario, forecast_date;
