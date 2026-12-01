with  __dbt__cte__rck_v_new_customer as (
--- chuyển từ view public.view_cs_new_customer

select distinct on (cta.requester_id)
    cta.ticket_id,
    cta.custom_fields,
    cta.requester_id,
    cta.ticket_source,
    cca.created_at as ngay_tao_khach,
    cf.chi_nhanh
from "new_product"."public"."cs_ticket_api" cta
left join "new_product"."public"."cs_contact_api" cca on cca.id = cta.requester_id
left join lateral (
    select x.value ->> 'value' as chi_nhanh
    from jsonb_array_elements(cta.custom_fields::jsonb) x(value)
    where (x.value ->> 'id')::integer = 9799
) cf on true
where cta.brand_id = 1
and cta.created_at >= '2026-05-01'::timestamp
and cca.created_at >= '2024-06-01'::timestamp
order by cta.requester_id, cta.ticket_id
),  __dbt__cte__rck_new_cus as (
--- khách hàng mới

select
    ngay_tao_khach,
    ticket_id,
    ticket_source,
    requester_id::text as requester_id,
    chi_nhanh
from __dbt__cte__rck_v_new_customer
),  __dbt__cte__rck_chat as (
--- nhân viên tiếp nhận chat đầu tiên của mỗi ticket

with chat as (
    select
        ticket_id,
        conversation_id,
        start_time,
        agent_email,
        agent_name,
        group_name,
        row_number() over (partition by ticket_id order by start_time, conversation_id) as no_conver
    from "new_product"."public"."cs_chat_api"
    where date(start_time) >= '2025-08-01'::date
    and brand_id = 1
)

select
    ticket_id,
    conversation_id,
    start_time,
    agent_email,
    agent_name,
    group_name
from chat
where no_conver = 1
),  __dbt__cte__rck_v_dv_moi as (
--- chuyển từ view public.view_cs_dv_moi

select distinct on (cta.ticket_id)
    cta.ticket_id,
    trim(both from split_part(ccf.value_lable, ']', 2)) as nhom_dv,
    cta.brand_id,
    cta.ticket_source as source
from "new_product"."public"."cs_ticket_api" cta
join lateral (
    select x.value ->> 'value' as value
    from jsonb_array_elements(cta.custom_fields::jsonb) x(value)
    where (x.value ->> 'id')::integer = 9794
) cf on true
left join "new_product"."public"."cs_custom_fields" ccf on ccf.value_id = cf.value
where cta.created_at > '2024-05-01 00:00:00'::timestamp
and ccf.value_lable is not null
order by cta.ticket_id, cta.updated_at desc
),  __dbt__cte__rck_dv_moi as (
select
    ticket_id,
    nhom_dv
from __dbt__cte__rck_v_dv_moi
),  __dbt__cte__rck_custom_fields as (
select
    value_id,
    trim(both from split_part(value_lable, ']', 2)) as value_lable
from "new_product"."public"."cs_custom_fields"
),  __dbt__cte__rck_deal as (
--- deal có người convert duy nhất

with deal as (
    select
        id,
        requester_id,
        convert_at,
        ticket_source,
        convert_by,
        created_at,
        row_number() over (partition by id) as no_deal
    from "new_product"."public"."cs_deal_detail_api_v2"
)

select
    d.id,
    d.created_at,
    d.requester_id,
    d.convert_by,
    a.username as convert_by1,
    a.group_name as group_name_convert,
    d.convert_at
from deal d
left join "new_product"."public"."cs_agents_api" a on a.id = d.convert_by
where d.convert_by <> 0
and d.convert_by is not null
and d.no_deal = 1
),  __dbt__cte__rck_v_inbox_all as (
--- chuyển từ view public.view_cs_inbox_all

select distinct on (cta.ticket_id)
    cta.ticket_id,
    cta.custom_fields,
    cta.requester_id,
    cta.ticket_source,
    cta.created_at,
    cf.chi_nhanh
from "new_product"."public"."cs_ticket_api" cta
left join lateral (
    select x.value ->> 'value' as chi_nhanh
    from jsonb_array_elements(cta.custom_fields::jsonb) x(value)
    where (x.value ->> 'id')::integer = 9799
) cf on true
where cta.brand_id = 1
and cta.created_at >= '2024-06-01 00:00:00'::timestamp
order by cta.ticket_id, cta.created_at
),  __dbt__cte__rck_inbox_all as (
select
    created_at,
    ticket_id,
    ticket_source,
    requester_id::text as requester_id,
    chi_nhanh
from __dbt__cte__rck_v_inbox_all
),  __dbt__cte__rck_crm_lead as (
select
    id,
    ticket_id,
    phone,
    create_date + interval '7 hours' as create_date_new,
    stage_id,
    type_crm_id
from "new_product"."public"."crm_lead"
where brand_etl = 1
and ticket_id <> 0
and ticket_id is not null
),  __dbt__cte__rck_combine as (
--- gộp 10 loại report, tương đương temp_output trong function op_convert_kangnam gốc

with new_cus as (
    select * from __dbt__cte__rck_new_cus
),
chat as (
    select * from __dbt__cte__rck_chat
),
dv_moi as (
    select * from __dbt__cte__rck_dv_moi
),
custom_fields as (
    select * from __dbt__cte__rck_custom_fields
),
deal as (
    select * from __dbt__cte__rck_deal
),
inbox_all as (
    select * from __dbt__cte__rck_inbox_all
),
crm_lead as (
    select * from __dbt__cte__rck_crm_lead
),

inbox_new as (
    select
        'inbox_new' as type_report,
        date(vcnc.ngay_tao_khach) as ngay_tao_khach,
        vcnc.ticket_id as ticket_id,
        vcnc.ticket_source,
        vcnc.requester_id,
        vcnc.chi_nhanh,
        vcdm.nhom_dv,
        c.agent_name as agent_name,
        c.group_name as group_name,
        ccf.value_lable as chinhanh
    from new_cus vcnc
    left join chat c on c.ticket_id = vcnc.ticket_id
    left join dv_moi vcdm on vcdm.ticket_id = vcnc.ticket_id
    left join custom_fields ccf on ccf.value_id = vcnc.chi_nhanh
),

convert_new as (
    select
        'convert_new' as type_report,
        date(vcnc.ngay_tao_khach) as ngay_tao_khach,
        cdda.id as ticket_id,
        vcnc.ticket_source,
        vcnc.requester_id,
        vcnc.chi_nhanh,
        vcdm.nhom_dv,
        cdda.convert_by1 as agent_name,
        cdda.group_name_convert as group_name,
        ccf.value_lable as chinhanh
    from new_cus vcnc
    left join dv_moi vcdm on vcdm.ticket_id = vcnc.ticket_id
    left join deal cdda on cdda.id = vcnc.ticket_id
    left join custom_fields ccf on ccf.value_id = vcnc.chi_nhanh
    where cdda.id is not null
),

inbox_all_r as (
    select
        'inbox_all' as type_report,
        date(vcnc.created_at) as ngay_tao_khach,
        vcnc.ticket_id as ticket_id,
        vcnc.ticket_source,
        vcnc.requester_id,
        vcnc.chi_nhanh,
        vcdm.nhom_dv,
        c.agent_name as agent_name,
        c.group_name as group_name,
        ccf.value_lable as chinhanh
    from inbox_all vcnc
    left join chat c on c.ticket_id = vcnc.ticket_id
    left join dv_moi vcdm on vcdm.ticket_id = vcnc.ticket_id
    left join custom_fields ccf on ccf.value_id = vcnc.chi_nhanh
),

convert_all_r as (
    select
        'convert_all' as type_report,
        date(vcnc.created_at) as ngay_tao_khach,
        cdda.id as ticket_id,
        vcnc.ticket_source,
        vcnc.requester_id,
        vcnc.chi_nhanh,
        vcdm.nhom_dv,
        cdda.convert_by1 as agent_name,
        cdda.group_name_convert as group_name,
        ccf.value_lable as chinhanh
    from inbox_all vcnc
    left join deal cdda on cdda.id = vcnc.ticket_id
    left join dv_moi vcdm on vcdm.ticket_id = vcnc.ticket_id
    left join custom_fields ccf on ccf.value_id = vcnc.chi_nhanh
    where cdda.id is not null
),

sdt_ketnoi as (
    select
        'sdt_ketnoi' as type_report,
        date(vcnc.created_at) as ngay_tao_khach,
        cl.ticket_id as ticket_id,
        vcnc.ticket_source,
        vcnc.requester_id,
        vcnc.chi_nhanh,
        vcdm.nhom_dv,
        cdda.convert_by1 as agent_name,
        cdda.group_name_convert as group_name,
        ccf.value_lable as chinhanh
    from inbox_all vcnc
    left join deal cdda on cdda.id = vcnc.ticket_id
    left join dv_moi vcdm on vcdm.ticket_id = cdda.id
    left join custom_fields ccf on ccf.value_id = vcnc.chi_nhanh
    left join (select * from crm_lead where stage_id in (7, 8, 18)) cl on cl.ticket_id = cdda.id
    where cdda.id is not null
    and cl.ticket_id is not null
),

sdt_henlich as (
    select
        'sdt_henlich' as type_report,
        date(vcnc.created_at) as ngay_tao_khach,
        cl2.ticket_id as ticket_id,
        vcnc.ticket_source,
        vcnc.requester_id,
        vcnc.chi_nhanh,
        vcdm.nhom_dv,
        cdda.convert_by1 as agent_name,
        cdda.group_name_convert as group_name,
        ccf.value_lable as chinhanh
    from inbox_all vcnc
    left join deal cdda on cdda.id = vcnc.ticket_id
    left join dv_moi vcdm on vcdm.ticket_id = cdda.id
    left join custom_fields ccf on ccf.value_id = vcnc.chi_nhanh
    left join (
        select ticket_id from crm_lead
        where type_crm_id = 2
        and stage_id not in (23)
    ) cl2 on cl2.ticket_id = cdda.id
    where cdda.id is not null
    and cl2.ticket_id is not null
),

convert_new1 as (
    select
        'convert_new1' as type_report,
        date(cdda.convert_at) as ngay_tao_khach,
        cdda.id as ticket_id,
        vcnc.ticket_source,
        vcnc.requester_id,
        vcnc.chi_nhanh,
        vcdm.nhom_dv,
        cdda.convert_by1 as agent_name,
        cdda.group_name_convert as group_name,
        ccf.value_lable as chinhanh
    from new_cus vcnc
    left join dv_moi vcdm on vcdm.ticket_id = vcnc.ticket_id
    left join deal cdda on cdda.id = vcnc.ticket_id
    left join custom_fields ccf on ccf.value_id = vcnc.chi_nhanh
    where cdda.id is not null
),

convert_all1 as (
    select
        'convert_all1' as type_report,
        date(cdda.convert_at) as ngay_tao_khach,
        cdda.id as ticket_id,
        vcnc.ticket_source,
        vcnc.requester_id,
        vcnc.chi_nhanh,
        vcdm.nhom_dv,
        cdda.convert_by1 as agent_name,
        cdda.group_name_convert as group_name,
        ccf.value_lable as chinhanh
    from inbox_all vcnc
    left join deal cdda on cdda.id = vcnc.ticket_id
    left join dv_moi vcdm on vcdm.ticket_id = vcnc.ticket_id
    left join custom_fields ccf on ccf.value_id = vcnc.chi_nhanh
    where cdda.id is not null
),

sdt_ketnoi1 as (
    select
        'sdt_ketnoi1' as type_report,
        date(cl.create_date_new) as ngay_tao_khach,
        cl.ticket_id as ticket_id,
        vcnc.ticket_source,
        vcnc.requester_id,
        vcnc.chi_nhanh,
        vcdm.nhom_dv,
        cdda.convert_by1 as agent_name,
        cdda.group_name_convert as group_name,
        ccf.value_lable as chinhanh
    from inbox_all vcnc
    left join deal cdda on cdda.id = vcnc.ticket_id
    left join dv_moi vcdm on vcdm.ticket_id = cdda.id
    left join custom_fields ccf on ccf.value_id = vcnc.chi_nhanh
    left join (select * from crm_lead where stage_id in (7, 8, 18)) cl on cl.ticket_id = cdda.id
    where cdda.id is not null
    and cl.ticket_id is not null
),

sdt_henlich1 as (
    select
        'sdt_henlich1' as type_report,
        date(cl2.create_date_new) as ngay_tao_khach,
        cl2.ticket_id as ticket_id,
        vcnc.ticket_source,
        vcnc.requester_id,
        vcnc.chi_nhanh,
        vcdm.nhom_dv,
        cdda.convert_by1 as agent_name,
        cdda.group_name_convert as group_name,
        ccf.value_lable as chinhanh
    from inbox_all vcnc
    left join deal cdda on cdda.id = vcnc.ticket_id
    left join dv_moi vcdm on vcdm.ticket_id = cdda.id
    left join custom_fields ccf on ccf.value_id = vcnc.chi_nhanh
    left join (
        select ticket_id, create_date_new from crm_lead
        where type_crm_id = 2
        and stage_id not in (23)
    ) cl2 on cl2.ticket_id = cdda.id
    where cdda.id is not null
    and cl2.ticket_id is not null
)

select * from inbox_new
union all
select * from convert_new
union all
select * from inbox_all_r
union all
select * from convert_all_r
union all
select * from sdt_ketnoi
union all
select * from sdt_henlich
union all
select * from convert_new1
union all
select * from convert_all1
union all
select * from sdt_ketnoi1
union all
select * from sdt_henlich1
),  __dbt__cte__rck_page as (
--- map ticket_id -> tên page facebook (qua cs_chat_api + dim_page)
--- distinct on (ticket_id): 1 ticket có thể match nhiều facebook_page_id/page_name, chỉ giữ 1 dòng đại diện để tránh nhân bản khi join

select distinct on (ticket_id)
    ticket_id,
    facebook_page_id,
    page_name
from (
    select
        cca.ticket_id,
        cca.facebook_page_id,
        dp.page_name
    from "new_product"."public"."cs_chat_api" cca
    left join "new_product"."public"."dim_page" dp on trim(dp.page_id::text) = trim(cca.facebook_page_id)
    where cca.brand_id = 1
    and cca.start_time >= '2025-01-01'
) t
order by ticket_id, facebook_page_id
), combine as (
    select * from __dbt__cte__rck_combine
),
page as (
    select * from __dbt__cte__rck_page
),
deal as (
    select * from __dbt__cte__rck_deal
),
new_cus as (
    select * from __dbt__cte__rck_v_new_customer
),
chat as (
    select * from __dbt__cte__rck_chat
)

select
    combine.*,
    row_number() over (
        partition by combine.type_report, combine.ticket_id
        order by combine.ngay_tao_khach
    ) as rnk,
    page.page_name,
    date(deal.convert_at) as ngay_chuyen_doi,
    deal.convert_by1 as nguoi_chuyen_doi,
    date(new_cus.ngay_tao_khach) as ngay_tao_khach_moi,
    chat.agent_name as nguoi_nhan_inbox_dau_tien
from combine
left join page on page.ticket_id = combine.ticket_id
left join deal on deal.id = combine.ticket_id
left join new_cus on new_cus.requester_id::text = combine.requester_id
left join chat on chat.ticket_id = combine.ticket_id