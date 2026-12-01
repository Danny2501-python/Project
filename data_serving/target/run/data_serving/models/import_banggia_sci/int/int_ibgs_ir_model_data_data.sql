
  
    

  create  table "new_product"."public"."int_ibgs_ir_model_data_data__dbt_tmp"
  
  
    as
  
  (
    with __dbt__cte__stg_ibgs_ir_model_data as (
select *
from "new_product"."public"."ir_model_data"
) select
    res_id,
    name,
    "module",
    model,
    date_update,
    brand_etl
from __dbt__cte__stg_ibgs_ir_model_data
where model in ('product.pricelist.item', 'product.pricelist', 'product.product')
  );
  