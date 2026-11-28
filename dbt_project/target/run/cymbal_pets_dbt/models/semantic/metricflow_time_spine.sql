
  
    

    create or replace table `gen-lang-client-0634138993`.`cymbal_pets_analytics`.`metricflow_time_spine`
      
    
    

    
    OPTIONS()
    as (
      

SELECT
  date_day
FROM UNNEST(
  GENERATE_DATE_ARRAY(DATE '2023-01-01', DATE '2026-12-31', INTERVAL 1 DAY)
) AS date_day
    );
  