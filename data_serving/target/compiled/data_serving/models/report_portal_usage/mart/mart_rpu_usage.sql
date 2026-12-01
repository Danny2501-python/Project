

with  __dbt__cte__stg_rpu_user_views as (
with source as (
    select * from "new_product"."public"."portal_guide_statistic_user_views_in_portal"

)

select * from source
),  __dbt__cte__stg_rpu_portal_report as (
with source as (
    select * from "new_product"."public"."portal_guide_core_portal_report"

)

select * from source
),  __dbt__cte__stg_rpu_report_type as (
with source as (
    select * from "new_product"."public"."portal_guide_core_report_type"

)

select * from source
),  __dbt__cte__stg_rpu_core_employee as (
with source as (
    select * from "new_product"."public"."portal_guide_core_employee"

)

select
    id,
    email,
    "name" as user_name

from source
),  __dbt__cte__stg_rpu_employees as (
with source as (
    select * from "new_product"."public"."stag_employees"


)

select * from source
),  __dbt__cte__int_rpu_employees as (
with pgce as (
    select * from __dbt__cte__stg_rpu_core_employee
),

se_source as (
    select * from __dbt__cte__stg_rpu_employees
),

employee_matched as (
    select
        pgce.id,
        pgce.email,
        pgce.user_name,
        se.employee,
        se.employee_code,
        se.department,
        se.job,
        se.company,
        se.sector,
        case
            when se.brand_id = 1 then 'Kangnam'
            when se.brand_id = 2 then 'Đông Á'
            when se.brand_id = 3 then 'Paris'
            when se.brand_id = 4 then 'Hồng Hà'
            when se.brand_id = 5 then 'Học Viện SCIAcademy'
            when se.brand_id = 7 then 'SCI'
        end brand,
        se.work_email
    from
        pgce
    left join lateral (
        select * from se_source se
        where
            case
                when pgce.email ilike '%@nhakhoaparis%' then concat(split_part(pgce.email, '@nhakhoaparis', 1), '@nhakhoaparis.com.vn')
                when pgce.email ilike '%@scigroup%' then concat(split_part(pgce.email, '@scigroup', 1), '@scigroupvn.com') 
                when pgce.email ilike '%@kangnam%' then concat(split_part(pgce.email, '@kangnam', 1), '@kangnam.vn')
                when pgce.email ilike '%@benhvienhongha%' then concat(split_part(pgce.email, '@benhvienhongha', 1), '@benhvienhongha.com.vn')
                when pgce.email ilike '%@dongabeauty%' then concat(split_part(pgce.email, '@dongabeauty', 1), '@dongabeauty.vn')
                else pgce.email
            end  =      
            case
                when se.work_email ilike '%@nhakhoaparis%' then concat(split_part(se.work_email, '@nhakhoaparis', 1), '@nhakhoaparis.com.vn')
                when se.work_email ilike '%@scigroup%' then concat(split_part(se.work_email, '@scigroup', 1), '@scigroupvn.com') 
                when se.work_email ilike '%@kangnam%' then concat(split_part(se.work_email, '@kangnam', 1), '@kangnam.vn')
                when se.work_email ilike '%@benhvienhongha%' then concat(split_part(se.work_email, '@benhvienhongha', 1), '@benhvienhongha.com.vn')
                when se.work_email ilike '%@dongabeauty%' then concat(split_part(se.work_email, '@dongabeauty', 1), '@dongabeauty.vn')
                else se.work_email
            end
        order by write_date desc 
        limit 1
    ) se on true
)

select * from employee_matched
),  __dbt__cte__stg_rpu_report_folder as (
with source as (
    select * from "new_product"."public"."portal_guide_core_report_folder"

)

select * from source
),  __dbt__cte__int_rpu_reports as (
with pgcpr as (
    select * from __dbt__cte__stg_rpu_portal_report
),

pgcrf_source as (
    select * from __dbt__cte__stg_rpu_report_folder
),

folder_hierarchy as (
    select
        pgcpr.id,
        concat('https://portal.scigroup.com.vn/Admin/Report/ViewReport?id=', pgcpr.id) as url,
        pgcpr.is_active,
        case 
            when pgcrf5."name" is not null then concat(pgcrf5."name", ' / ', pgcrf4."name",  ' / ', pgcrf3."name", ' / ', pgcrf2."name",  ' / ', pgcrf."name") 
            when pgcrf4."name" is not null and pgcrf5."name" is null then  concat(pgcrf4."name",  ' / ', pgcrf3."name", ' / ', pgcrf2."name",  ' / ', pgcrf."name")  
            when pgcrf3."name" is not null and pgcrf4."name" is null and pgcrf5."name" is null then concat(pgcrf3."name", ' / ', pgcrf2."name",  ' / ', pgcrf."name")  
            when pgcrf2."name" is not null and pgcrf3."name" is null and pgcrf4."name" is null and pgcrf5."name" is null then concat(pgcrf2."name",  ' / ', pgcrf."name")  
            when pgcrf."name" is not null and pgcrf2."name" is null and pgcrf3."name" is null and pgcrf4."name" is null and pgcrf5."name" is null then pgcrf."name"
        end as folder_report
    from
        pgcpr
    left join pgcrf_source pgcrf on
        pgcrf.id = pgcpr.report_folder_id
    left join pgcrf_source pgcrf2 on
        pgcrf.parent_id = pgcrf2.id
    left join pgcrf_source pgcrf3 on
        pgcrf2.parent_id = pgcrf3.id
    left join pgcrf_source pgcrf4 on
        pgcrf3.parent_id = pgcrf4.id
    left join pgcrf_source pgcrf5 on
        pgcrf4.parent_id = pgcrf5.id
)

select * from folder_hierarchy
), pgsuvip as (

    select * from __dbt__cte__stg_rpu_user_views
),

pgcpr as (
    select * from __dbt__cte__stg_rpu_portal_report
),

pgcrt as (
    select * from __dbt__cte__stg_rpu_report_type
),

pgce as (
    select * from __dbt__cte__int_rpu_employees
),

sss as (
    select * from __dbt__cte__int_rpu_reports
)

select
	pgsuvip.*,
	pgcpr."name" as name_report,
	pgcpr.is_kpi,
	pgcrt."name" as report_type,
	initcap(pgce.user_name) as user_name,
	pgce.email,
	pgce.department,
	pgce.job,
	pgce.company,
	pgce.brand,
	pgce.sector,
	pgce.work_email,
	sss.url,
	sss.folder_report,
	sss.is_active
from
	pgsuvip
left join pgcpr on
	pgsuvip.portal_report_id = pgcpr.id
left join pgcrt on 
	pgcrt.id = pgcpr.report_type_id
left join pgce on
	pgce.id = pgsuvip.employee_id
left join sss on 
    sss.id = pgsuvip.portal_report_id
where 
    pgcpr."name" is not null 
    and pgce.user_name not ilike '%test%'