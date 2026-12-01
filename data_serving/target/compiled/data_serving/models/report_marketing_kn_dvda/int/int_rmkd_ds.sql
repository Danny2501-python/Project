with __dbt__cte__stg_rmkd_cline as (
-- CRM Line đã dedup cross brand_etl (0 cũ, 1 mới, sync, + crm_line_product)
select cl.id, cl.crm_id, cl.product_id, cl.stage, cl.create_date, cl.brand_etl
from "new_product"."public"."crm_line" cl
where cl.brand_etl = 0 and brand_id = 1
  and not exists (select 1 from "new_product"."public"."crm_line" x where x.brand_etl = 1 and x.id = cl.id)
  and not exists (select 1 from "new_product"."public"."crm_sync_brand" x where x.brand_etl = 3 and x.id_old = cl.id)

union all

select cl.id, cl.crm_id, cl.product_id, cl.stage, cl.create_date, cl.brand_etl
from "new_product"."public"."crm_line" cl
where cl.brand_etl = 1 and cl.create_date < '20250801'

union all

select cl3.id, cl3.crm_id, cl2.product_id, cl3.stage, cl2.create_date, csl.brand_etl
from "new_product"."public"."crm_sync_crm_line" csl
left join "new_product"."public"."crm_line" cl2 on cl2.id = csl.id_old and cl2.brand_etl = 0
left join "new_product"."public"."crm_line" cl3 on cl3.id = csl.crm_line_id and csl.brand_etl = cl3.brand_etl
where csl.brand_etl = 1

union all

select cl.id, cl.crm_id, cl.product_id, cl.stage, cl.create_date, cl.brand_etl
from "new_product"."public"."crm_line" cl
where cl.brand_etl = 1 and cl.create_date >= '20250801'
  and not exists (select 1 from "new_product"."public"."crm_sync_crm_line" x where x.brand_etl = 1 and x.crm_line_id = cl.id)

union all

select id, booking_id, product_id, stage_line_product, create_date, brand_etl
from "new_product"."public"."crm_line_product"
where brand_etl in (0, 1)
),  __dbt__cte__stg_rmkd_ecl as (
-- ECL: CRM Lead đã dedup cross brand_etl (0 cũ, 1 mới, sync)
select cl.ticket_id, cl.overseas_vietnamese as vk, cl.contact_name, cl.id, cl.code_customer, cl.phone,
       cl.arrival_date, cl.create_date, cl.create_on, cl.booking_date, cl.name, cl.amount_paid,
       cl.type_crm_id, cl.type_data_partner, cl.type, cl.active, cl.brand_id, cl.company_id,
       cl.campaign_id, cl.stage_id, cl.department_id, cl.source_id, cl.create_by,
       cl.create_by_department, cl.brand_etl, cl.state_id
from "new_product"."public"."crm_lead" cl
where cl.brand_etl = 0 and brand_id = 1
  and not exists (select 1 from "new_product"."public"."crm_lead" x where x.brand_etl = 1 and x.id = cl.id)
  and not exists (select 1 from "new_product"."public"."crm_sync_brand" x where x.brand_etl = 1 and x.id_old = cl.id)

union all

select cl.ticket_id, cl.overseas_vietnamese as vk, cl.contact_name, cl.id, cl.code_customer, cl.phone,
       cl.arrival_date, cl.create_date, cl.create_on, cl.booking_date, cl.name, cl.amount_paid,
       cl.type_crm_id, cl.type_data_partner, cl.type, cl.active, cl.brand_id, cl.company_id,
       cl.campaign_id, cl.stage_id, cl.department_id, cl.source_id, cl.create_by,
       cl.create_by_department, cl.brand_etl, cl.state_id
from "new_product"."public"."crm_lead" cl
where cl.brand_etl = 1 and cl.create_date < '20250801'

union all

select cl2.ticket_id, cl3.overseas_vietnamese as vk, cl3.contact_name, cl3.id, cl3.code_customer, cl3.phone,
       coalesce(cl2.arrival_date, cl3.arrival_date), cl2.create_date, cl2.create_on, cl2.booking_date,
       cl3.name, cl3.amount_paid, cl3.type_crm_id, cl3.type_data_partner, cl3.type, cl3.active,
       cl3.brand_id, cl3.company_id, cl2.campaign_id, cl3.stage_id, cl3.department_id,
       cl2.source_id, cl2.create_by, cl2.create_by_department, cl3.brand_etl, cl3.state_id
from "new_product"."public"."crm_sync_brand" csb
left join "new_product"."public"."crm_lead" cl2 on cl2.id = csb.id_old and cl2.brand_etl = 0
left join "new_product"."public"."crm_lead" cl3 on cl3.id = csb.crm_id and csb.brand_etl = cl3.brand_etl
where csb.brand_etl = 1

union all

select cl.ticket_id, cl.overseas_vietnamese as vk, cl.contact_name, cl.id, cl.code_customer, cl.phone,
       cl.arrival_date, cl.create_date, cl.create_on, cl.booking_date, cl.name, cl.amount_paid,
       cl.type_crm_id, cl.type_data_partner, cl.type, cl.active, cl.brand_id, cl.company_id,
       cl.campaign_id, cl.stage_id, cl.department_id, cl.source_id, cl.create_by,
       cl.create_by_department, cl.brand_etl, cl.state_id
from "new_product"."public"."crm_lead" cl
where cl.brand_etl = 1 and cl.create_date >= '20250801'
  and not exists (select 1 from "new_product"."public"."crm_sync_brand" x where x.brand_etl = 1 and x.crm_id = cl.id)
) -- DS: Doanh Số — doanh thu từ stag_payment_transfer (Laser/Spa/Card)

select
    sp.product                                                                        as ten_dv,
    ss.source                                                                         as "Nguon",
    ss.category_source                                                                as "Nhom_nguon",
    case when ss.source like '%Facebook%' then 'FB'
         when ss.source like '%Seo%'
           or ss.source like '%Google%'
           or ss.source like '%Hotline%' then 'Web'
         else 'Khác' end                                                              as kenh,
    date(std.payment_date)                                                            as date,
    sp.product_category                                                               as nhom_dv,
    case when (case when cl3.vk = 'marketing' then 'Việt Kiều' else mrc.name end) = 'VIỆN THẨM MỸ KANGNAM BẠCH MAI'
              then 'BỆNH VIỆN KANGNAM HÀ NỘI'
         when (case when cl3.vk = 'marketing' then 'Việt Kiều' else mrc.name end)
              in ('BỆNH VIỆN KANGNAM NGUYỄN TRÃI', 'BỆNH VIỆN KANGNAM SÀI GÒN')
              then 'BỆNH VIỆN KANGNAM SÀI GÒN'
         else  (case when cl3.vk = 'marketing' then 'Việt Kiều' else mrc.name end)
    end                                                                               as chi_nhanh,
    case when rcs.name = 'Thành phố Hồ Chí Minh' then 'SÀI GÒN'
         when rcs.name = 'Thành phố Hà Nội'       then 'Hà Nội'
         when rcs.name is null                     then 'KXĐ'
         when rcs.code not like '%VN-%'            then 'Việt Kiều'
         else rcs.name end                                                            as local_k,
    std.payment::text                                                                 as "Metric",
    'DS'                                                                              as type_data
from "new_product"."public"."stag_payment_transfer" std
left join __dbt__cte__stg_rmkd_cline cl2 on cl2.id = std.clineid and cl2.crm_id = std.crm_id
left join __dbt__cte__stg_rmkd_ecl   cl3 on cl2.crm_id = cl3.id
left join "new_product"."public"."res_country_state"  rcs on rcs.id = cl3.state_id and rcs.brand_etl = 1
left join "new_product"."public"."view_stag_products"  sp  on sp.product_id = cl2.product_id and sp.brand_etl = 1
left join "new_product"."public"."stag_sources"        ss  on ss.old_id = cl3.source_id and ss.brand_id = 1
left join "new_product"."public"."m_res_company"       mrc on mrc.id = std.company_id and mrc.brand_etl = 1
left join lateral (
    select b.brand_id
    from "new_product"."public"."res_company_trans_field" b
    where b.id = std.company_id
      and date(b.expiration_date) >= date(std.payment_date)
    limit 1
) cn on true
where std.brand_id = 1
  and std.brand_etl in (0, 1)
  and cn.brand_id = 1
  and sp.his_service_type in ('Laser', 'Spa', 'Card')