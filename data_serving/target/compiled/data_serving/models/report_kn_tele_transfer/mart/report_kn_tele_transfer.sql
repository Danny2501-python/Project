with  __dbt__cte__ktt_first_headsale as (
SELECT DISTINCT ON (c.ticket_id)
           c.ticket_id,
           c.commentator_id AS first_user_id,
           date(c.created_at)     AS first_date,
           a.username,
           a.email,
        a.group_name
          --- dp.page_name
    FROM "new_product"."public"."cs_deal_api_trans_comments" c
    ----join page p on p.ticket_id = c.ticket_id 
    ----join dim_page dp on dp.page_id = p.facebook_page_id
    left JOIN "new_product"."public"."cs_agents_api" a
   --- join cs_contact_api cca on cca.
      ON c.commentator_id = a.id
    WHERE a.group_name ilike ('%head%') 
    ORDER BY c.ticket_id, c.created_at
),  __dbt__cte__ktt_lead as (
select id, 
	   name lead_booking,
	   create_uid ,
	   source_id ,
	   new_source_id ,
	   date(create_date +'7 hour') create_date,
	   date(arrival_date  +'7 hour') arrival_date,
	   date(booking_date  +'7 hour') booking_date,
	   create_by_department ,
	   type_data_partner ,
	   overseas_vietnamese ,
	   code_customer,
	   contact_name,
	   phone,
	   ticket_id,
	   stage_id,
	   company_id,
	   state_id,
	   type,
	   type_crm_id,
	   customer_come,
	  -- create_uid,
	   reason_cancel_booking   
from "new_product"."public"."crm_lead"  
where brand_etl =1  and active = true
),  __dbt__cte__ktt_se as (
select   se.employee,
        se.work_email,
        se.user_id,
        se.brand_etl
from "new_product"."public"."view_stag_employees_user" se 
where brand_etl =1
),  __dbt__cte__ktt_deal as (
select id, requester_id
from "new_product"."public"."cs_deal_detail_api_v2"
where brand_id =1
),  __dbt__cte__ktt_contact as (
select * 
from "new_product"."public"."cs_contact_api"
where brand_id =1
),  __dbt__cte__ktt_cline as (
select
        ecl2.id,
        ecl2.total_received,
        ecl2.product_id,
        ecl2.crm_id,
        ecl2.brand_etl,
        ecl2.stage
from "new_product"."public"."crm_line" ecl2
where ecl2.brand_etl = 1

union all

select
        clp.id,
        clp.total_received,
        clp.product_id,
        clp.booking_id as crm_id,
        clp.brand_etl,
        clp.stage_line_product as stage
from "new_product"."public"."crm_line_product" clp
where clp.brand_etl = 1
),  __dbt__cte__ktt_payment as (
select
        id,
        payment_date,
        payment,
        ma_phieu, --lấy mã phiếu nhưng code đang để vao_so
        company_id,
        brand_etl,
        brand_id,
        crm_id,
        clineid,
        product_id
 from "new_product"."public"."stag_payment_transfer" spt
 where brand_etl =1
),  __dbt__cte__ktt_company as (
select * 
from "new_product"."public"."m_res_company" 
where brand_etl =1
),  __dbt__cte__ktt_ad_page as (
---xác định ad_name và page của ticket
with a as (
	select cca.ticket_id ,
cca.facebook_page_id , 
dp.page_name 
from "new_product"."public"."cs_chat_api" cca
left join "new_product"."public"."dim_page" dp on trim(dp.page_id::text)  = trim(cca.facebook_page_id)
where cca.brand_id =1   --- and  dp.brand_etl=1   
  and       cca.facebook_page_id is not null  
and cca.start_time >='20250101'--- and cca.ticket_id  = 697744558
group by 1, 2, 3
),
b as (
select *,
row_number() over(partition by ticket_id order by facebook_page_id ) rnk
from a 
)
select *
from b where rnk=1
),  __dbt__cte__ktt_country_state as (
select
        id,
        brand_etl,
        name tinh
from "new_product"."public"."res_country_state"
where brand_etl =1
),  __dbt__cte__ktt_combine as (
--- xác định lead cũ / mới

with first_headsale as (
    select * from __dbt__cte__ktt_first_headsale
),

lead as (
    select * from __dbt__cte__ktt_lead
),

se as (
    select se.*, ct.group_name from __dbt__cte__ktt_se se
    left join  "new_product"."public"."cs_agents_api" ct on se.work_email = ct.email
),

deal as (
    select * from __dbt__cte__ktt_deal
),

contact as (
    select * from __dbt__cte__ktt_contact
),

utm_source as (
    select *
    from "new_product"."public"."utm_source"
    where brand_etl = 1
),

cline as (
    select * from __dbt__cte__ktt_cline
),

view_stag_products as (
    select *
    from "new_product"."public"."view_stag_products"
    where brand_etl = 1
),

payment as (
    select * from __dbt__cte__ktt_payment
),

team_group as (
    select * from "new_product"."public"."table_team_sale_trans_field"
),
company as (
   select * from __dbt__cte__ktt_company 
),
stag_sources as (
    select * from "new_product"."public"."stag_sources"
),
ctg_sources as (
    select * from "new_product"."public"."crm_category_source" where brand_etl =1
)
select
    coalesce(f.ticket_id::text, cl.ticket_id::text, '0')
        || '-' || coalesce(cl.id::text, '0')
        || '-' || coalesce(cl2.id::text, '0')
        || '-' || coalesce(spt.id::text, '0')   as row_key,
    ct.phone_no,
    ct.username,
    dl.id                                       as deal_id,
    us.name                                     as source_new,
    cs.name as ctg_source_new,
    ss.source,
    ss.category_source,
    cl.create_date - f.first_date               as diff_date,
    coalesce(f.first_date, cl.create_date)      as first_date,
   coalesce(f.username ,   se.employee )                              as first_user,
   coalesce( f.group_name, se.group_name) group_name,
   se.group_name group_name_create,
    se.employee                                 as create_user,
    cl.*,
    case
        when lower(f.username) = lower(se.employee)
             and cl.create_date - f.first_date <= 30
        then 'SĐT mới'
        when lower(f.username) = lower(se.employee)
             and cl.create_date - f.first_date > 30
        then 'SĐT cũ'
        when lower(f.username) <> lower(se.employee)
             and cl.create_date > f.first_date
        then 'SĐT cũ'
        when lower(f.username) <> lower(se.employee) --bổ sung thêm cái này
             and cl.create_date = f.first_date
        then 'SĐT mới'
        else 'SĐT mới' --đổi từ khác thành SDT mới
    end                                          as "group_data",
    spt.id                                        as payment_id,
    spt.payment_date,
    spt.payment,
    spt.ma_phieu,
    sp.product_category,
    sp.product,
    cl2.id                                        as line_id,
    cl2.stage,
    cl2.total_received,
    c.name chinhanh,
    p.page_name,
    sp.his_service_type,
    sp.surgery_type,
    rcs.tinh
from first_headsale f
full outer join lead cl on f.ticket_id = cl.ticket_id
left join se on se.user_id = cl.create_uid
left join company c on c.id =cl.company_id
left join deal dl on dl.id = coalesce(f.ticket_id, cl.ticket_id)
left join __dbt__cte__ktt_ad_page p on p.ticket_id = coalesce(f.ticket_id, cl.ticket_id)
left join stag_sources ss on ss.old_id =cl.source_id
left join contact ct on ct.id = dl.requester_id
left join utm_source us on cl.new_source_id = us.id
left join ctg_sources cs on cs.id = us.category_id
left join cline cl2 on cl.id = cl2.crm_id
left join view_stag_products sp on sp.product_id = cl2.product_id
left join payment spt
    on spt.crm_id = cl.id
    and spt.clineid = cl2.id
    and spt.product_id = sp.product_id
left join __dbt__cte__ktt_country_state rcs on rcs.id = cl.state_id
), a as (
select upper(first_user) user_report,
 * from __dbt__cte__ktt_combine
where lower(first_user) = lower(create_user)
union all
select upper(first_user) user_report ,
 * from __dbt__cte__ktt_combine
where create_user is null
union all
select upper(create_user) user_report,
 * from __dbt__cte__ktt_combine
where first_user is null and create_user is not null
)
select 'data_report' as type_report,
*
from a
union all 
select 'data_expand_create' as type_report, ---lấy từ lead trở đi
    upper(create_user) user_report ,
 * from __dbt__cte__ktt_combine
where lower(first_user) <> lower(create_user)
union all
select 'data_expand' as type_report, ---lấy từ lead trở đi
upper(first_user) user_report ,
 * from __dbt__cte__ktt_combine
where lower(first_user) <> lower(create_user)