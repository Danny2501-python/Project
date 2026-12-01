select
    value_id,
    trim(both from split_part(value_lable, ']', 2)) as value_lable
from "new_product"."public"."cs_custom_fields"