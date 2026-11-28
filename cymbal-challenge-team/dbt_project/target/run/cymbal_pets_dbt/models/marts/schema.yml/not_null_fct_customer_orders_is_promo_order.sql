
    
    select
      count(*) as failures,
      count(*) != 0 as should_warn,
      count(*) != 0 as should_error
    from (
      
    
  
    
    



select is_promo_order
from `gen-lang-client-0634138993`.`cymbal_pets_analytics`.`fct_customer_orders`
where is_promo_order is null



  
  
      
    ) dbt_internal_test