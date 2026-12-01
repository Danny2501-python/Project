select id,
        name as trang_thai, 
        brand_etl 
from "new_product"."public"."crm_stage" ecs
where brand_etl =1