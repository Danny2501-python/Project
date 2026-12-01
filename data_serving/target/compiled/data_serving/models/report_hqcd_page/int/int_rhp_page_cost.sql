-- =============================================================================
-- int_rhp_page_cost
-- Stream: Chi phí Facebook (Cost_fb_cd)
-- Nguồn: report_marketing_ad_cost_kn_v2
-- =============================================================================

with  __dbt__cte__stg_rhp_product_ctg_map as (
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
), pmap as (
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