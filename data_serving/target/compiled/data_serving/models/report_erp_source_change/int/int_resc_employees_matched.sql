with  __dbt__cte__stg_resc_employees as (
select * from "new_product"."public"."stag_employees"
), se as (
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