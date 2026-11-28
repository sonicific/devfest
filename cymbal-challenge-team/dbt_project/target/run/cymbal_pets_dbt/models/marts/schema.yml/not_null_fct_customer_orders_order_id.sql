
    
    select
      count(*) as failures,
      count(*) != 0 as should_warn,
      count(*) != 0 as should_error
    from (
      
    
  
    
    



select order_id
from `gen-lang-client-0634138993`.`cymbal_pets_analytics`.`fct_customer_orders`
where order_id is null



  
  
      
    ) dbt_internal_test