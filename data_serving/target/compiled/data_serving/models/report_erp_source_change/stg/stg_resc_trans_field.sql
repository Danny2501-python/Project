with source as (
    select * from "new_product"."public"."view_ks_crm_lead_trans_field"
)
select * from source where type_data = 'source'