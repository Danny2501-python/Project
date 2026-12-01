
-- =============================================================================
-- int_rhp_page_inbox
-- Stream: Inbox Facebook (cs_ticket_api)
-- Dedup theo ticket_id, gắn page qua service_id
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
), psm as (
    select * from __dbt__cte__stg_rhp_page_service_map
    where map_scope = 'all'
),

inbox_deduped as (
    select created_at, requester_id, ticket_id, service_id
    from (
        select
            cta.created_at,
            cta.requester_id,
            cta.ticket_id,
            cta.service_id,
            row_number() over (partition by cta.ticket_id order by cta.ticket_id) as rn
        from "new_product"."public"."cs_ticket_api" cta
        where cta.brand_id    = 1
          and cta.created_at >= '2025-01-01'
          and cta.ticket_source in ('Inbox Facebook', 'Inbox Facebook Out')
    ) t
    where rn = 1
),

inbox_with_page as (
    select
        itd.created_at,
        itd.requester_id,
        itd.ticket_id,
        psm.service_name,
        psm.page_id
    from inbox_deduped itd
    left join psm on psm.service_id = itd.service_id
)

select
    date(created_at)   as date,
    requester_id       as metric,
    'inbox'            as bang,
    service_name       as page,
    ticket_id,
    0::numeric         as sub_mt,
    0                  as "?column?",
    '@'                as email,
    'abc'              as bp,
    page_id,
    null::text         as dv_mb,
    null::text         as dv_ht,
    null::text         as local,
    null::text         as vk
from inbox_with_page