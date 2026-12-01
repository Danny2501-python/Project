-- =============================================================================
-- int_rhp_page_deal
-- Stream: Deal Facebook (convert_type = 1, ticket_source like '%Facebook%')
-- Lấy nhóm dịch vụ qua custom_field id = 9794
-- =============================================================================

with  __dbt__cte__stg_rhp_page_service_map as (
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
), psm as (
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