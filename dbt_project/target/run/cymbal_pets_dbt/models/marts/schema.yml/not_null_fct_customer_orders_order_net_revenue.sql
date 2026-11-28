
    
    select
      count(*) as failures,
      count(*) != 0 as should_warn,
      count(*) != 0 as should_error
    from (
      
    
  
    
    



select order_net_revenue
from `gen-lang-client-0634138993`.`cymbal_pets_analytics`.`fct_customer_orders`
where order_net_revenue is null



  
  
      
    ) dbt_internal_test