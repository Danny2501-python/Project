select id as line_id,
        total_received as tong_tien,
        product_id,
        booking_id,
        brand_etl
from "new_product"."public"."crm_line_product"
where brand_etl =1