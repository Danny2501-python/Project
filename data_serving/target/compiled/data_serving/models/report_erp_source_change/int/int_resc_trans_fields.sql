with  __dbt__cte__stg_resc_trans_field as (
with source as (
    select * from "new_product"."public"."view_ks_crm_lead_trans_field"
)
select * from source where type_data = 'source'
),  __dbt__cte__stg_resc_employees as (
select * from "new_product"."public"."stag_employees"
),  __dbt__cte__int_resc_employees_matched as (
with se as (
    select * from __dbt__cte__stg_resc_employees
)
select 
    employee, 
    employee_code, 
    department,
    kn_user_id, 
    pr_user_id, 
    user_id as old_user_id
from se
), v as (
    select * from __dbt__cte__stg_resc_trans_field
),
se as (
    select * from __dbt__cte__int_resc_employees_matched
)
select 
    v.id as crm_id, v.booking, v.old_data, v.new_data, 
    v.date_changed as stag_date_changed, v.brand_etl,
    se.employee as user_changed
from v
left join se on 
    (v.brand_etl = 1 and se.kn_user_id = v.write_uid) or 
    (v.brand_etl = 3 and se.pr_user_id = v.write_uid) or
    (v.brand_etl = 0 and se.old_user_id = v.write_uid)