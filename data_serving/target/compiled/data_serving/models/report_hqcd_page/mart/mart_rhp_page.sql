
with __dbt__cte__int_rhp_page_lead as (
-- =============================================================================
-- int_rhp_page_lead
-- Stream: Lead (bang = 'lead') từ ds_unified, gắn page qua inbox ticket_id
-- =============================================================================

with
cline_data as (
    select * from "new_product"."public"."stg_rhp_mv_cline" where part_line in (1, 2, 3, 4)
),
ecl_kh as (
    select * from "new_product"."public"."stg_rhp_mv_ecl" where part in (1, 2, 3, 4)
),

lead_raw as (
    select
        mft.ngay_tao             as payment_date,
        mft.id                   as crm_id,
        mft.cp                   as sub_mt,
        mft.bang,
        mft.chi_nhanh,
        mft.company_id,
        sp.product_category      as dv_ht,
        gpc.kdtc_product_ctg     as dv_mb,
        gpc.kdtc_service_type,
        dkh.overseas_vietnamese,
        dkh.ticket_id,
        mft.work_email
    from "new_product"."public"."stg_rhp_mv_lead_mb"         mft
    left join "new_product"."public"."ggs_kdtc_product_ctg"  gpc  on gpc.kdtc_product_ctg_id = mft.nhom_dv_id
    left join ecl_kh                                         dkh  on dkh.id = mft.id
    left join cline_data                                     cd   on cd.crm_id = mft.id
    left join "new_product"."public"."stag_products"          sp   on sp.product_id = cd.product_id
    where mft.nguon       = 'MD - Facebook'
      and mft.bang in ('lkt', 'lnew')   -- chỉ lấy lead
),

lead_normalized as (
    select
        payment_date                                        as date,
        crm_id                                             as metric,
        'lead'                                             as bang,
        ticket_id,
        sub_mt,
        '@'                                                as email,
        'abc'                                              as bp,
        dv_mb,
        dv_ht,
        case when company_id in (4, 12) then 'HỒ CHÍ MINH'
             else chi_nhanh
        end                                                as local,
        case when overseas_vietnamese = 'marketing' then 'International'
             else 'Domestic'
        end                                                as vk
    from lead_raw
),

inbox_ref as (
    select * from "new_product"."public"."int_rhp_page_inbox"
)

select
    ln.date,
    ln.metric,
    ln.bang,
    ibx.page,
    ln.ticket_id,
    ln.sub_mt,
    0                                                      as "?column?",
    ln.email,
    ln.bp,
    ibx.page_id,
    ln.dv_mb,
    ln.dv_ht,
    ln.local,
    ln.vk,
    row_number() over (partition by ln.metric order by ln.metric) as rnk
from lead_normalized ln
left join inbox_ref ibx on ibx.ticket_id = ln.ticket_id
),  __dbt__cte__stg_rhp_page_service_map as (
-- =============================================================================
-- stg_rhp_page_service_map
-- Mapping service_id → page_id từ cs_services_api
-- Giữ 2 dạng:
--   • map_all : tất cả service_type (dùng cho deal & inbox join)
--   • map_inbox: chỉ 'Inbox Facebook', dedup by page_id (dùng cho DS allocation)
-- =============================================================================

with map_all as (
    select
        service_type,
        service_id,
        service_name,
        split_part(detail, '''', 4) as page_id
    from "new_product"."public"."cs_services_api"
    where detail   is not null
      and brand_id = 1
),

map_inbox as (
    select service_type, service_id, service_name, page_id
    from (
        select *,
               row_number() over (partition by page_id) as rn
        from   map_all
        where  service_type = 'Inbox Facebook'
    ) t
    where rn = 1
)

select
    'all'   as map_scope,
    service_type, service_id, service_name, page_id
from map_all

union all

select
    'inbox' as map_scope,
    service_type, service_id, service_name, page_id
from map_inbox
),  __dbt__cte__stg_rhp_product_ctg_map as (
-- =============================================================================
-- stg_rhp_product_ctg_map
-- Override kdtc_product_ctg_id cho một số nhóm dịch vụ đặc biệt
-- =============================================================================

select
    upper(product_category) as product_category,
    case
        when product_category = 'TRẺ HÓA VÙNG KÍN/NHŨ HOA' then 4
        when product_category = 'BOTOX - FILLER'             then 1
        when product_category = 'SPA KHÁC'                   then 4
        when product_category = 'PTTM KHÁC'                  then 4
        when product_category = 'PHỤ THU DỊCH VỤ'           then 1
        when product_category = 'PHỤ THU KHÁC'               then 1
        else kdtc_product_ctg_id
    end                     as kdtc_product_ctg_id
from "new_product"."public"."view_stag_products"
where brand_etl = 1
group by 1, 2
),  __dbt__cte__int_rhp_page_deal as (
-- =============================================================================
-- int_rhp_page_deal
-- Stream: Deal Facebook (convert_type = 1, ticket_source like '%Facebook%')
-- Lấy nhóm dịch vụ qua custom_field id = 9794
-- =============================================================================

with psm as (
    select * from __dbt__cte__stg_rhp_page_service_map
    where map_scope = 'all'
),

pmap as (
    select * from __dbt__cte__stg_rhp_product_ctg_map
),

deal_fields_raw as (
    select
        cda.created_at                               as date,
        cda.requester_id                             as metric,
        cda.id                                       as ticket_id,
        psm.service_name,
        psm.page_id,
        cf_elem ->> 'id'                             as cf_id,
        cf_elem ->> 'value'                          as cf_value
    from "new_product"."public"."cs_deal_detail_api_v2" cda
    left join psm on psm.service_id = cda.service_id
    cross join lateral jsonb_array_elements(cda.custom_fields::jsonb) cf_elem
    where cda.brand_id     = 1
      and cda.created_at  >= '2025-01-01'
      and cda.ticket_source like '%Facebook%'
      and cda.convert_type = 1
)

select
    d.date,
    d.metric,
    'deal'                                       as bang,
    d.service_name                               as page,
    d.ticket_id,
    0::numeric                                   as sub_mt,
    0                                            as "?column?",
    '@'                                          as email,
    'abc'                                        as bp,
    d.page_id,
    gkc.kdtc_product_ctg                         as dv_mb,
    trim(split_part(ccf.value_lable, ']', 2))   as dv_ht,
    null::text                                   as local,
    null::text                                   as vk
from deal_fields_raw d
left join "new_product"."public"."cs_custom_fields" ccf
       on ccf.value_id = d.cf_value
left join pmap
       on upper(pmap.product_category) = upper(trim(split_part(ccf.value_lable, ']', 2)))
left join "new_product"."public"."ggs_kdtc_product_ctg" gkc
       on gkc.kdtc_product_ctg_id = pmap.kdtc_product_ctg_id
where d.cf_id = '9794'
),  __dbt__cte__int_rhp_page_cost as (
-- =============================================================================
-- int_rhp_page_cost
-- Stream: Chi phí Facebook (Cost_fb_cd)
-- Nguồn: report_marketing_ad_cost_kn_v2
-- =============================================================================

with pmap as (
    select * from __dbt__cte__stg_rhp_product_ctg_map
)

select
    a.date                                                  as date,
    a."Metric"::numeric                                     as metric,
    'chi_phi_fb'                                            as bang,
    a.page                                                  as page,
    0::bigint                                               as ticket_id,
    0::numeric                                              as sub_mt,
    0                                                       as "?column?",
    '@'                                                     as email,
    'abc'                                                   as bp,
    a.page_id,
    coalesce(gkc.kdtc_product_ctg, a.nhom_dv)              as dv_mb,
    a.nhom_dv                                               as dv_ht,
    a.chi_nhanh                                             as local,
    case
        when upper(a.chi_nhanh) in ('VIỆT KIỀU', 'QUỐC TẾ') then 'International'
        else 'Domestic'
    end                                                     as vk
from "new_product"."public"."report_marketing_ad_cost_kn_v2" a
left join pmap                 on upper(a.nhom_dv) = pmap.product_category
left join "new_product"."public"."ggs_kdtc_product_ctg" gkc
       on gkc.kdtc_product_ctg_id = pmap.kdtc_product_ctg_id
where a.type_data = 'Cost_fb_cd'
),  __dbt__cte__int_rhp_page_ds as (
-- =============================================================================
-- int_rhp_page_ds
-- Stream: Doanh số + Lead gắn page (qua inbox ticket_id)
-- Phân bổ DS chưa có page theo tỷ trọng (khớp logic gốc rate < 1)
-- =============================================================================

with
-- Partitioned view helpers
cline_ds as (
    select * from "new_product"."public"."stg_rhp_mv_cline" where part_line in (1, 3, 5, 6)
),
cline_data as (
    select * from "new_product"."public"."stg_rhp_mv_cline" where part_line in (1, 2, 3, 4)
),
ecl_kh as (
    select * from "new_product"."public"."stg_rhp_mv_ecl" where part in (1, 2, 3, 4)
),
ecl_ds as (
    select * from "new_product"."public"."stg_rhp_mv_ecl" where part in (1, 3, 5, 6)
),

-- Thanh toán thực tế (Payment → bang = 'ds')
payment_raw as (
    select
        spt.payment_date,
        spt.crm_id,
        spt.payment                      as sub_mt,
        'payment'                        as bang,
        mrc.name                         as chi_nhanh,
        mrc.id                           as company_id,
        sp.product_category              as dv_ht,
        gpc.kdtc_product_ctg             as dv_mb,
        gpc.kdtc_service_type,
        cl.overseas_vietnamese,
        cl.ticket_id,
        se.login                         as work_email
    from (select * from "new_product"."public"."stag_payment_transfer" where brand_etl in (0, 1)) spt
    left join "new_product"."public"."m_res_company"        mrc on mrc.id = spt.company_id
                                                               and mrc.brand_id  = 1
                                                               and mrc.brand_etl = 1
    left join ecl_ds                                        cl  on cl.id  = spt.crm_id
    left join "new_product"."public"."stag_sources"          ss  on ss.old_id = cl.source_id
    left join cline_ds                                      cl2 on cl2.id = spt.clineid
    left join "new_product"."public"."stag_products"         sp  on sp.product_id = cl2.product_id
    left join "new_product"."public"."ggs_kdtc_product_ctg"  gpc on gpc.kdtc_product_ctg_id = sp.kdtc_product_ctg_id
    left join "new_product"."public"."res_users"             se  on se.id = cl.create_by and se.brand_etl = 1
    where mrc.brand_id        = 1
      and spt.product_type   <> 'cosmetic'
      and ss.source           = 'MD - Facebook'
      and spt.payment_date   >= '2025-08-01'
),

-- Lead doanh số từ T8/2025 (bang 'lkt'/'lnew' → lead, khác → ds)
lead_raw as (
    select
        mft.ngay_tao             as payment_date,
        mft.id                   as crm_id,
        mft.cp                   as sub_mt,
        mft.bang,
        mft.chi_nhanh,
        mft.company_id,
        sp.product_category      as dv_ht,
        gpc.kdtc_product_ctg     as dv_mb,
        gpc.kdtc_service_type,
        dkh.overseas_vietnamese,
        dkh.ticket_id,
        mft.work_email
    from "new_product"."public"."stg_rhp_mv_lead_mb"         mft
    left join "new_product"."public"."ggs_kdtc_product_ctg"  gpc  on gpc.kdtc_product_ctg_id = mft.nhom_dv_id
    left join ecl_kh                                         dkh  on dkh.id = mft.id
    left join cline_data                                     cd   on cd.crm_id = mft.id
    left join "new_product"."public"."stag_products"          sp   on sp.product_id = cd.product_id
    where mft.nguon = 'MD - Facebook'
),

-- Union payment + lead
ds_unified as (
    select
        payment_date, crm_id, sub_mt,
        'ds'  as bang,
        chi_nhanh, company_id, dv_ht, dv_mb, kdtc_service_type,
        overseas_vietnamese, ticket_id, work_email
    from payment_raw

    union all

    select
        payment_date, crm_id, sub_mt,
        case when bang in ('lkt', 'lnew') then 'lead' else 'ds' end as bang,
        chi_nhanh, company_id, dv_ht, dv_mb, kdtc_service_type,
        overseas_vietnamese, ticket_id, work_email
    from lead_raw
),

-- Chuẩn hóa local + vk
ds_normalized as (
    select
        payment_date                                        as date,
        crm_id                                             as metric,
        bang,
        ticket_id,
        sub_mt,
        '@'                                                as email,
        'abc'                                              as bp,
        dv_mb,
        dv_ht,
        case when company_id in (4, 12) then 'HỒ CHÍ MINH'
             else chi_nhanh
        end                                                as local,
        case when overseas_vietnamese = 'marketing' then 'International'
             else 'Domestic'
        end                                                as vk
    from ds_unified
),

-- Inbox with page (dùng để gắn page_id vào DS qua ticket)
inbox_ref as (
    select * from "new_product"."public"."int_rhp_page_inbox"
),

-- Gắn page_id qua inbox ticket_id
ds_with_page as (
    select
        dsn.date,
        dsn.metric,
        dsn.bang,
        ibx.page    as service_name,
        dsn.ticket_id,
        dsn.sub_mt,
        dsn.email,
        dsn.bp,
        ibx.page_id,
        dsn.dv_mb,
        dsn.dv_ht,
        dsn.local,
        dsn.vk
    from ds_normalized dsn
    left join inbox_ref ibx on ibx.ticket_id = dsn.ticket_id
),

-- Tỷ lệ DS theo page (khớp logic gốc: chỉ page có ds_page > 1)
page_ds_by_page as (
    select page_id, sum(sub_mt) as ds_page
    from ds_with_page
    where page_id is not null and bang = 'ds'
    group by page_id
),

page_rate as (
    select
        p.page_id,
        p.ds_page,
        t.ds_total,
        p.ds_page / t.ds_total as rate
    from page_ds_by_page p
    cross join (
        select sum(sub_mt) as ds_total
        from ds_with_page
        where page_id is not null and bang = 'ds'
    ) t
    where p.ds_page > 1
),

-- Phân bổ DS chưa gắn được page (join rate < 1 — khớp gốc)
ds_allocated as (
    select
        dwp.date, dwp.metric, dwp.bang,
        psm.service_name,
        dwp.ticket_id,
        dwp.sub_mt * pr.rate    as sub_mt,
        dwp.email, dwp.bp,
        pr.page_id,
        dwp.dv_mb, dwp.dv_ht, dwp.local, dwp.vk
    from ds_with_page dwp
    left join page_rate pr on pr.rate < 1
    left join __dbt__cte__stg_rhp_page_service_map psm
           on text(psm.page_id) = text(pr.page_id)
           and psm.map_scope = 'inbox'
    where dwp.service_name is null
      and dwp.bang = 'ds'
)

-- DS có page (gắn được qua ticket)
select date, metric, bang, service_name as page, ticket_id,
       sub_mt, 0 as "?column?", email, bp, page_id, dv_mb, dv_ht, local, vk
from ds_with_page
where bang = 'ds' and page_id is not null

union all

-- DS phân bổ theo tỷ trọng
select date, metric, bang, service_name as page, ticket_id,
       sub_mt, 0 as "?column?", email, bp, page_id, dv_mb, dv_ht, local, vk
from ds_allocated
) -- =============================================================================
-- mart_report_hqcd_page
-- Báo cáo hqcd theo Page Facebook — union 5 luồng:
--   Lead | Deal | Inbox | Cost | DS
-- Output: khớp 100% với report_hqcd_page_old.sql (kể cả ?column?)
-- =============================================================================

select date, metric, bang, page, ticket_id, sub_mt, 0,
       email, bp, page_id, dv_mb, dv_ht, local, vk, rnk
from __dbt__cte__int_rhp_page_lead

union all
select date, metric, bang, page, ticket_id, sub_mt, 0,
       email, bp, page_id, dv_mb, dv_ht, local, vk, 0 as rnk
from __dbt__cte__int_rhp_page_deal

union all
select date, metric, bang, page, ticket_id, sub_mt, 0,
       email, bp, page_id, dv_mb, dv_ht, local, vk, 0 as rnk
from "new_product"."public"."int_rhp_page_inbox"

union all
select date, metric, bang, page, ticket_id, sub_mt, 0,
       email, bp, page_id, dv_mb, dv_ht, local, vk, 0 as rnk
from __dbt__cte__int_rhp_page_cost

union all
select date, metric, bang, page, ticket_id, sub_mt, 0,
       email, bp, page_id, dv_mb, dv_ht, local, vk, 0 as rnk
from __dbt__cte__int_rhp_page_ds