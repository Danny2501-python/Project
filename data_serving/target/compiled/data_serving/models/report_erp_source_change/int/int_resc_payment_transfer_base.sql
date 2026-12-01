with  __dbt__cte__stg_resc_payment_transfer as (
select * from "new_product"."public"."stag_payment_transfer"
),  __dbt__cte__stg_resc_products as (
select * from "new_product"."public"."stag_products"
),  __dbt__cte__stg_resc_m_res_company as (
select * from "new_product"."public"."m_res_company"
),  __dbt__cte__stg_resc_res_brand as (
select * from "new_product"."public"."res_brand"
), s as (
    select * from __dbt__cte__stg_resc_payment_transfer
),
s2 as (
    select * from __dbt__cte__stg_resc_products
),
m as (
    select * from __dbt__cte__stg_resc_m_res_company
),
r as (
    select * from __dbt__cte__stg_resc_res_brand
)
select 
    s.*, 
    s2.product, 
    m."name" as company_ds, 
    r."name" as brand_ds 
from s 
left join s2 on s.product_id = s2.product_id
left join m on m.id = s.company_id and m.brand_etl = s.brand_etl 
left join r on r.id = m.brand_id and m.brand_etl = r.brand_etl