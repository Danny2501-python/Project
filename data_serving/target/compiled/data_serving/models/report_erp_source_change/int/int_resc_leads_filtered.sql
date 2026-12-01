with  __dbt__cte__stg_resc_crm_lead as (
select * from "new_product"."public"."crm_lead"
), cl as (
    select * from __dbt__cte__stg_resc_crm_lead
)
select distinct cl.id, cl.brand_etl
from cl
inner join cl cl2 on cl2.lead_id = cl.id and cl2.brand_etl = cl.brand_etl
where cl."type" = 'lead'