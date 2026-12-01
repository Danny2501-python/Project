select 
        cl.id clineid,
        cl.product_id,
        cl.stage,
        cl.reason_line_cancel,
        cl.cancel_user,
        cl.crm_id
from "new_product"."public"."crm_line" cl
where brand_etl=3
union all
select 
        cl.id clineid,
        cl.product_id,
        cl.stage_line_product,
        '' reason_line_cancel,
        null cancel_user,
        cl.booking_id
from "new_product"."public"."crm_line_product" cl
where brand_etl=3