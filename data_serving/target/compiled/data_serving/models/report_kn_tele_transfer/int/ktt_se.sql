select   se.employee,
        se.work_email,
        se.user_id,
        se.brand_etl
from "new_product"."public"."view_stag_employees_user" se 
where brand_etl =1