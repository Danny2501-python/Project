select user_id,
crm_line_id,
brand_etl
from "new_product"."public"."crm_information_consultant" cic
where "role" = 'recept'