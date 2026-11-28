
    
    

with all_values as (

    select
        business_channel as value_field,
        count(*) as n_records

    from `gen-lang-client-0634138993`.`cymbal_pets_analytics`.`fct_customer_orders`
    group by business_channel

)

select *
from all_values
where value_field not in (
    'B2B','B2C'
)


