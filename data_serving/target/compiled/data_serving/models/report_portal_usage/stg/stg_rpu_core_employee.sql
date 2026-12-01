with source as (
    select * from "new_product"."public"."portal_guide_core_employee"

)

select
    id,
    email,
    "name" as user_name

from source