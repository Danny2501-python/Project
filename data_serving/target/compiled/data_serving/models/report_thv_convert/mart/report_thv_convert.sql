with  __dbt__cte__rtc_v_new_customer as (
--- chuyển từ view_cs_new_customer (bản Kangnam)
--- cs_ticket_api_thv/cs_contact_api_thv chỉ chứa dữ liệu THV nên không cần filter brand_id
--- ngày tạo khách ưu tiên lấy từ cs_contact_api_thv; nếu không có (bảng này thiếu dữ liệu nặng ở
--- giai đoạn 2026-01..2026-04, chỉ khớp được 5-11% ticket) thì lấy ngày tạo ticket nhỏ nhất của khách hàng đó

select distinct on (cta.requester_id)
    cta.ticket_id,
    cta.custom_fields,
    cta.requester_id,
    cta.ticket_source,
    coalesce(cca.created_at, min(cta.created_at) over (partition by cta.requester_id)) as ngay_tao_khach
from "new_product"."public"."cs_ticket_api_thv" cta
left join "new_product"."public"."cs_contact_api_thv" cca on cca.id = cta.requester_id
order by cta.requester_id, cta.created_at
),  __dbt__cte__rtc_new_cus as (
--- khách hàng mới

select
    ngay_tao_khach,
    ticket_id,
    ticket_source,
    requester_id::text as requester_id
from __dbt__cte__rtc_v_new_customer
),  __dbt__cte__rtc_chat as (
---Bảng chat, lấy thời gian chat đầu tiên của ticket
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
    from "new_product"."public"."cs_chat_api_thv"
    where date(start_time) >= '2025-08-01'::date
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
),  __dbt__cte__rtc_v_dv_moi as (
--- chuyển từ view_cs_dv_moi (bản Kangnam), custom_field_id 10829 = "Nhóm dịch vụ" bên THV
--- value_lable của cs_custom_fields_thv không có định dạng "[...] " nên không cần split_part/trim như bản gốc

select distinct on (cta.ticket_id)
    cta.ticket_id,
    ccf.value_lable as nhom_dv,
    cta.brand_id,
    cta.ticket_source as source
from "new_product"."public"."cs_ticket_api_thv" cta
join lateral (
    select x.value ->> 'value' as value
    from jsonb_array_elements(cta.custom_fields::jsonb) x(value)
    where (x.value ->> 'id')::integer = 10829
) cf on true
left join "new_product"."public"."cs_custom_fields_thv" ccf on ccf.value_id = cf.value
where cta.created_at > '2024-05-01 00:00:00'::timestamp
and ccf.value_lable is not null
order by cta.ticket_id, cta.updated_at desc
),  __dbt__cte__rtc_dv_moi as (
select
    ticket_id,
    nhom_dv
from __dbt__cte__rtc_v_dv_moi
),  __dbt__cte__rtc_deal as (
--- tách thông tin người được gán (assignee) từ cột json assignee trên cs_deal_detail_api_v2_thv

select
    id,
    requester_id,
    ticket_source,
    created_at,
    convert_by,
    convert_at,
    assignee_id,
    (nullif(assignee, '')::jsonb ->> 'id')::numeric as assignee_user_id,
    nullif(assignee, '')::jsonb ->> 'username' as assignee_username,
    nullif(assignee, '')::jsonb ->> 'email' as assignee_email,
    nullif(assignee, '')::jsonb ->> 'phone_no' as assignee_phone,
    nullif(assignee, '')::jsonb ->> 'agent_id' as assignee_agent_id,
    (nullif(assignee, '')::jsonb ->> 'role_id')::integer as assignee_role_id,
    (nullif(assignee, '')::jsonb ->> 'group_id')::integer as assignee_group_id,
    nullif(assignee, '')::jsonb ->> 'group_name' as assignee_group_name
from "new_product"."public"."cs_deal_detail_api_v2_thv"
),  __dbt__cte__rtc_v_inbox_all as (
--- chuyển từ view_cs_inbox_all (bản Kangnam)
--- cs_ticket_api_thv chỉ chứa dữ liệu THV nên không cần filter brand_id

select distinct on (cta.ticket_id)
    cta.ticket_id,
    cta.custom_fields,
    cta.requester_id,
    cta.ticket_source,
    cta.created_at
from "new_product"."public"."cs_ticket_api_thv" cta
where cta.created_at >= '2024-06-01 00:00:00'::timestamp
order by cta.ticket_id, cta.created_at
),  __dbt__cte__rtc_inbox_all as (
select
    created_at,
    ticket_id,
    ticket_source,
    requester_id::text as requester_id
from __dbt__cte__rtc_v_inbox_all
),  __dbt__cte__rtc_crm_lead as (
select
    id,
    ticket_id,
    phone,
    create_date + interval '7 hours' as create_date_new,
    stage_id,
    type_crm_id,
    create_uid
from "new_product"."public"."crm_lead"
where brand_etl = 8
and ticket_id <> 0
and ticket_id is not null
),  __dbt__cte__rtc_employees as (
select
    user_id,
    employee,
    team,
    department
from "new_product"."public"."view_stag_employees_user"
where brand_etl = 8
),  __dbt__cte__rtc_combine as (
--- gộp 10 loại report, tương đương temp_output trong function op_convert_kangnam gốc
--- bản THV: bỏ cột chi_nhanh (không có custom field tương đương bên cs_custom_fields_thv),
--- dùng deal.assignee_username/assignee_group_name thay cho convert_by1/group_name_convert
--- vì convert_by hầu như rỗng bên THV (chỉ ~16/45276 deal có convert_by), còn assignee thì luôn có

with new_cus as (
    select * from __dbt__cte__rtc_new_cus
),
chat as (
    select * from __dbt__cte__rtc_chat
),
dv_moi as (
    select * from __dbt__cte__rtc_dv_moi
),
deal as (
    select * from __dbt__cte__rtc_deal
),
inbox_all as (
    select * from __dbt__cte__rtc_inbox_all
),
crm_lead as (
    select * from __dbt__cte__rtc_crm_lead
),
employees as (
    select * from __dbt__cte__rtc_employees
),

inbox_new as (
    select
        'inbox_new' as type_report,
        date(vcnc.ngay_tao_khach) as ngay_tao_khach,
        vcnc.ticket_id as ticket_id,
        vcnc.ticket_source,
        vcnc.requester_id,
        vcdm.nhom_dv,
        c.agent_name as agent_name,
        c.group_name as group_name
    from new_cus vcnc
    left join chat c on c.ticket_id = vcnc.ticket_id
    left join dv_moi vcdm on vcdm.ticket_id = vcnc.ticket_id
),

--- convert_new: giống convert_all (tổng lead từ crm_lead) nhưng chỉ tính lead đầu tiên của mỗi
--- số điện thoại (sđt trước đó chưa từng tạo lead/booking nào khác)
convert_new as (
    select
        'convert_new' as type_report,
        date(cl.create_date_new) as ngay_tao_khach,
        cl.ticket_id as ticket_id,
        vcnc.ticket_source,
        cl.phone,
        vcdm.nhom_dv,
        e.employee as agent_name,
        e.department as group_name
    from (
        select distinct on (phone) *
        from crm_lead 
        where type_crm_id=1
        order by phone, create_date_new
    ) cl
    left join inbox_new vcnc on vcnc.ticket_id = cl.ticket_id
    left join dv_moi vcdm on vcdm.ticket_id = cl.ticket_id
    left join employees e on e.user_id = cl.create_uid
),

inbox_all_r as (
    select
        'inbox_all' as type_report,
        date(vcnc.created_at) as ngay_tao_khach,
        vcnc.ticket_id as ticket_id,
        vcnc.ticket_source,
        vcnc.requester_id,
        vcdm.nhom_dv,
        c.agent_name as agent_name,
        c.group_name as group_name
    from inbox_all vcnc
    left join chat c on c.ticket_id = vcnc.ticket_id
    left join dv_moi vcdm on vcdm.ticket_id = vcnc.ticket_id
),
sdt_ketnoi as (
    select
        'sdt_ketnoi' as type_report,
        date(cl.create_date_new) as ngay_tao_khach,
        cl.ticket_id as ticket_id,
        vcnc.ticket_source,
        cl.phone,
        vcdm.nhom_dv,
        ---cdda.assignee_username as
        se.employee agent_name,
        se.department -- as group_name
    from inbox_all vcnc
    ---left join deal cdda on cdda.id = vcnc.ticket_id
    left join dv_moi vcdm on vcnc.ticket_id = vcdm.ticket_id
    left join (select * from crm_lead where stage_id in (7, 8, 18) and type_crm_id= 1) cl  on cl.ticket_id = vcnc.ticket_id
    left join employees se on se.user_id =cl.create_uid
    where /*cdda.id is not null
    and */cl.ticket_id is not null
),

sdt_henlich as (
    select
        'sdt_henlich' as type_report,
        date(cl2.create_date_new) as ngay_tao_khach,
        cl2.ticket_id as ticket_id,
        vcnc.ticket_source,
        cl2.phone,
        ---vcnc.requester_id,
        vcdm.nhom_dv,
         se.employee agent_name,
        se.department -- as group_name
    from inbox_all vcnc
   --- left join deal cdda on cdda.id = vcnc.ticket_id
    left join dv_moi vcdm on vcdm.ticket_id = vcnc.ticket_id
    left join (
        select ticket_id, create_date_new, create_uid, phone from crm_lead
        where type_crm_id = 2
        and stage_id not in (23)
    ) cl2 on cl2.ticket_id = vcnc.ticket_id
    left join employees se on se.user_id =cl2.create_uid
    where/* cdda.id is not null
    and*/ cl2.ticket_id is not null
),

--- convert_all: tổng tất cả lead tạo ERP, không giới hạn stage_id như sdt_ketnoi/sdt_henlich,
--- thời điểm tạo là thời điểm tạo lead (create_date_new), nhân viên là người tạo lead (create_uid)
--- (thay thế convert_all cũ vốn lấy từ inbox_all+deal)
convert_all as (
    select
        'convert_all' as type_report,
        date(cl.create_date_new) as ngay_tao_khach,
        cl.ticket_id as ticket_id,
        vcnc.ticket_source,
        cl.phone,
        --vcnc.requester_id,
        vcdm.nhom_dv,
        e.employee as agent_name,
        e.department as group_name
    from (select * from crm_lead where type_crm_id=1) cl
    left join inbox_all vcnc on vcnc.ticket_id = cl.ticket_id
    left join dv_moi vcdm on vcdm.ticket_id = cl.ticket_id
    left join employees e on e.user_id = cl.create_uid
)

select * from inbox_new
union all
select * from convert_new
union all
select * from inbox_all_r
union all
select * from sdt_ketnoi
union all
select * from sdt_henlich
union all
select * from convert_all
),  __dbt__cte__rtc_page as (
--- map ticket_id -> tên page facebook (qua cs_chat_api_thv + dim_page)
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
    from "new_product"."public"."cs_chat_api_thv" cca
    left join "new_product"."public"."dim_page" dp on trim(dp.page_id::text) = trim(cca.facebook_page_id)
    where cca.start_time >= '2025-01-01'
) t
order by ticket_id, facebook_page_id
), combine as (
    select * from __dbt__cte__rtc_combine
),
page as (
    select * from __dbt__cte__rtc_page
),
deal as (
    select * from __dbt__cte__rtc_deal
),
new_cus as (
    select * from __dbt__cte__rtc_v_new_customer
),
chat as (
    select * from __dbt__cte__rtc_chat
)

select
    combine.*,
    row_number() over (
        partition by combine.type_report, combine.ticket_id
        order by combine.ngay_tao_khach
    ) as rnk,
    page.page_name,
    date(deal.convert_at) as ngay_chuyen_doi,
    deal.assignee_username as nguoi_chuyen_doi,
    date(new_cus.ngay_tao_khach) as ngay_tao_khach_moi,
    chat.agent_name as nguoi_nhan_inbox_dau_tien
from combine
left join page on page.ticket_id = combine.ticket_id
left join deal on deal.id = combine.ticket_id
left join new_cus on new_cus.requester_id::text = combine.requester_id
left join chat on chat.ticket_id = combine.ticket_id