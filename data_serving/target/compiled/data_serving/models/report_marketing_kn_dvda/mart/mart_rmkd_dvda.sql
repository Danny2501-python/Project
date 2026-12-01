
-- =============================================================================
-- mart_report_marketing_kn_dvda
-- Union 8 streams: DC, DS, Lead, Inbox, TC, CFB, BK, HL
-- + re_map (tinh_noi) + region join
-- =============================================================================

with  __dbt__cte__stg_common_tongquan_khachhang as (
WITH ecl AS (
    SELECT * FROM "new_product"."public"."crm_lead" WHERE brand_etl = 1
),
cline AS (
    SELECT * FROM "new_product"."public"."crm_line" WHERE brand_etl = 1
),
a AS (
    SELECT   
        ROW_NUMBER() OVER (PARTITION BY ecl.id ORDER BY ecl2.id) AS thu_tu,
        ecl.reason_cancel_booking,
        ecl.type_data_partner AS kh_cu_moi,
        ecl.overseas_vietnamese AS vk,
        ecl.contact_name AS Ten_Khach,
        ecl2.id AS line_id,
        ecl.id AS id,
        ecl.code_customer AS Ma_KH,
        ecl.phone AS sdt,
        DATE(ecl.arrival_date + '07:00:00'::interval) AS Ngay_den_cua,
        ecl.type_crm_id AS Loai_ban_ghi, 
        DATE(ecl.create_on + '07:00:00'::interval) AS Ngay_tao,
        DATE(ecl.arrival_date + '07:00:00'::interval) AS Ngay_dc,
        DATE(ecl.booking_date + '07:00:00'::interval) AS Ngay_hl,
        DATE(spt.payment_date + '00:00:00'::interval) AS Ngay_tt,
        CASE 
            WHEN ecl.arrival_date IS NOT NULL THEN ecl.arrival_date::DATE 
            ELSE ecl.create_on::DATE 
        END AS Date_Time,
        ecl."name" AS Ma_Booking,
        se.employee AS Nhan_Vien,
        spt.payment AS doanh_so,
        ecl2.total_received AS Tong_tien,
        CASE WHEN spt.id IS NOT NULL THEN 'posted' ELSE 'no_money' END AS vao_so,
        ecs2.name AS Trang_Thai,
        CASE 
            WHEN spt.id LIKE '%to%' THEN 'Transfer'
            WHEN spt.id LIKE '%ti%' THEN 'Recieve'
            ELSE ecl2.stage
        END AS Line_tt,
        CASE
            WHEN ecl.arrival_date IS NOT NULL AND ecs2.name IN ('Won', 'Đặt cọc', 'Đang xử lý') THEN 'Thành Công'
            WHEN ecl.arrival_date IS NOT NULL AND ecs2.name NOT IN ('Won', 'Đặt cọc', 'Đang xử lý') THEN 'Đến Cửa'
            WHEN ecl.arrival_date IS NULL AND ecl.type_crm_id = '2' THEN 'Booking'
            WHEN ecl.arrival_date IS NULL AND ecl.type_crm_id = '1' THEN 'Lead'
        END AS Phan_Loai_Khach,
        ect.name AS Loai_BK,
        CASE 
            WHEN spt.payment = 0 OR spt.payment IS NULL THEN erb3."name" 
            ELSE erb."name" 
        END AS Thuong_hieu,
        sp.product_category AS Nhom_DV,
        sp.product AS Ten_DV,
        CASE 
            WHEN spt.payment = 0 OR spt.payment IS NULL THEN mrc3."name" 
            ELSE mrc."name" 
        END AS Chi_Nhanh,
        CASE 
            WHEN spt.payment = 0 OR spt.payment IS NULL THEN mrc3.id 
            ELSE mrc.id 
        END AS chinhanhphanquyen,
        ecl.create_by_department AS Phong_ban_nguoi_tao,
        ss.source AS Nguon_moi,
        ss.newcat_source AS Nhom_nguon_moi,
        ecl.source_id AS Nguon_bk_id,
        sp.default_code AS id_dv,
        spt.ma_phieu,
        CONCAT(ecl.id, ecl2.id, spt.id) AS fk,
        CAST(NULL AS FLOAT) AS tien_ap
    FROM ecl 
    LEFT JOIN "new_product"."public"."res_brand" erb3 ON erb3.id = ecl.brand_id AND erb3.brand_etl = 1 
    LEFT JOIN "new_product"."public"."m_res_company" mrc3 ON mrc3.id = ecl.company_id AND mrc3.brand_etl = 1
    LEFT JOIN cline ecl2 ON ecl2.crm_id = ecl.id
    LEFT JOIN "new_product"."public"."stag_products" sp ON sp.product_id = ecl2.product_id  
    LEFT JOIN (SELECT * FROM "new_product"."public"."stag_payment_transfer" spt WHERE spt.brand_etl IN (0,1)) spt 
        ON spt.clineid = ecl2.id AND spt.crm_id = ecl.id 
    LEFT JOIN (SELECT * FROM "new_product"."public"."account_payment" eap WHERE eap.brand_etl IN (0,1)) eap 
        ON eap."name" = spt.ma_phieu  
    LEFT JOIN "new_product"."public"."m_res_company" mrc ON mrc.id = spt.company_id AND mrc.brand_etl = 1
    LEFT JOIN "new_product"."public"."res_brand" erb ON erb.id = mrc.brand_id AND erb.brand_etl = 1 
    LEFT JOIN "new_product"."public"."stag_employees" se ON se.kn_user_id = ecl.create_by
    LEFT JOIN "new_product"."public"."crm_stage" ecs2 ON ecs2.id = ecl.stage_id AND ecs2.brand_etl = 1
    LEFT JOIN "new_product"."public"."crm_type" ect ON ect.id = ecl.type_crm_id AND ect.brand_etl = 1
    LEFT JOIN "new_product"."public"."stag_sources" ss ON ss.old_id = ecl.source_id
    WHERE DATE(ecl.create_on) >= '2024-01-01'
        AND ecl.active = true 
        AND ecl.create_by <> 0
)
SELECT * FROM a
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
),  __dbt__cte__int_rmkd_dc as (
-- DC: Đến Cửa — khách đến cửa thực tế (loai_ban_ghi=2, sdt not null)

select
    stks.ten_dv,
    stks.nguon_moi                                                                    as "Nguon",
    stks.nhom_nguon_moi                                                               as "Nhom_nguon",
    case when stks.nguon_moi like '%Facebook%' then 'FB'
         when stks.nguon_moi like '%Seo%'
           or stks.nguon_moi like '%Google%'
           or stks.nguon_moi like '%Hotline%' then 'Web'
         else 'Khác' end                                                              as kenh,
    stks.ngay_den_cua                                                                 as date,
    stks.nhom_dv,
    case when (case when stks.vk = 'marketing' then 'Việt Kiều' else stks.chi_nhanh end) = 'VIỆN THẨM MỸ KANGNAM BẠCH MAI'
              then 'BỆNH VIỆN KANGNAM HÀ NỘI'
         when (case when stks.vk = 'marketing' then 'Việt Kiều' else stks.chi_nhanh end)
              in ('BỆNH VIỆN KANGNAM NGUYỄN TRÃI', 'BỆNH VIỆN KANGNAM SÀI GÒN')
              then 'BỆNH VIỆN KANGNAM SÀI GÒN'
         else  (case when stks.vk = 'marketing' then 'Việt Kiều' else stks.chi_nhanh end)
    end                                                                               as chi_nhanh,
    case when rcs.name = 'Thành phố Hồ Chí Minh' then 'SÀI GÒN'
         when rcs.name = 'Thành phố Hà Nội'       then 'Hà Nội'
         when rcs.name is null                     then 'KXĐ'
         when rcs.code not like '%VN-%'            then 'Việt Kiều'
         else rcs.name end                                                            as local_k,
    stks.sdt                                                                          as "Metric",
    'DC'                                                                              as type_data
from __dbt__cte__stg_common_tongquan_khachhang stks
left join lateral (
    select b.brand_id
    from "new_product"."public"."res_company_trans_field" b
    where b.id = stks.chinhanhphanquyen
      and date(b.expiration_date) >= date(stks.ngay_den_cua)
    limit 1
) cn on true
left join __dbt__cte__stg_rmkd_ecl cl on cl.id = stks.id
left join "new_product"."public"."res_country_state" rcs on rcs.id = cl.state_id and rcs.brand_etl = 1
where stks.ngay_den_cua >= '20230601'
  and cn.brand_id = 1
  and stks.nhom_dv <> 'Sản Phẩm'
  and stks.nhom_dv is not null
  and stks.loai_ban_ghi = 2
  and stks.sdt is not null
  and stks.date_time between '2022-01-01' and current_date
),  __dbt__cte__stg_rmkd_cline as (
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
),  __dbt__cte__int_rmkd_ds as (
-- DS: Doanh Số — doanh thu từ stag_payment_transfer (Laser/Spa/Card)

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
),  __dbt__cte__int_rmkd_lead as (
-- Lead: khách tạo mới có trạng thái tiềm năng/tham khảo/đặt lịch

select
    stks.ten_dv,
    stks.nguon_moi                                                                    as "Nguon",
    stks.nhom_nguon_moi                                                               as "Nhom_nguon",
    case when stks.nguon_moi like '%Facebook%' then 'FB'
         when stks.nguon_moi like '%Seo%'
           or stks.nguon_moi like '%Google%'
           or stks.nguon_moi like '%Hotline%' then 'Web'
         else 'Khác' end                                                              as kenh,
    stks.ngay_tao                                                                     as date,
    stks.nhom_dv,
    case when (case when stks.vk = 'marketing' then 'Việt Kiều' else stks.chi_nhanh end) = 'VIỆN THẨM MỸ KANGNAM BẠCH MAI'
              then 'BỆNH VIỆN KANGNAM HÀ NỘI'
         when (case when stks.vk = 'marketing' then 'Việt Kiều' else stks.chi_nhanh end)
              in ('BỆNH VIỆN KANGNAM NGUYỄN TRÃI', 'BỆNH VIỆN KANGNAM SÀI GÒN')
              then 'BỆNH VIỆN KANGNAM SÀI GÒN'
         else  (case when stks.vk = 'marketing' then 'Việt Kiều' else stks.chi_nhanh end)
    end                                                                               as chi_nhanh,
    case when rcs.name = 'Thành phố Hồ Chí Minh' then 'SÀI GÒN'
         when rcs.name = 'Thành phố Hà Nội'       then 'Hà Nội'
         when rcs.name is null                     then 'KXĐ'
         when rcs.code not like '%VN-%'            then 'Việt Kiều'
         else rcs.name end                                                            as local_k,
    stks.sdt                                                                          as "Metric",
    'Lead'                                                                            as type_data
from __dbt__cte__stg_common_tongquan_khachhang stks
left join lateral (
    select b.brand_id
    from "new_product"."public"."res_company_trans_field" b
    where b.id = stks.chinhanhphanquyen
      and date(b.expiration_date) >= date(stks.ngay_tao)
    limit 1
) cn on true
left join __dbt__cte__stg_rmkd_ecl cl on cl.id = stks.id
left join "new_product"."public"."res_country_state" rcs on rcs.id = cl.state_id and rcs.brand_etl = 1
where cn.brand_id = 1
  and stks.loai_ban_ghi = 1
  and stks.ngay_tao >= '20230601'
  and stks.nhom_dv <> 'Sản Phẩm'
  and stks.nhom_dv is not null
  and stks.trang_thai in ('Tiềm năng', 'Tham khảo', 'Đặt lịch')
  and stks.sdt is not null
  and stks.ngay_tao between '2022-01-01' and current_date
),  __dbt__cte__int_rmkd_inbox as (
-- Inbox: tin nhắn Facebook Inbox từ m_inbox_kangnam
select
    'DV'                                                                        as ten_dv,
    'IB'                                                                        as "Nguon",
    'IB'                                                                        as "Nhom_nguon",
    'FB'                                                                        as kenh,
    date(mik."ngày")                                                            as date,
    cns.nhom_dv,
    case when upper(coalesce(i."chi nhánh", 'VK')) = 'HÀ NỘI'
              then 'BỆNH VIỆN KANGNAM HÀ NỘI'
         when upper(coalesce(i."chi nhánh", 'VK')) = 'HCM'
              then 'BỆNH VIỆN KANGNAM SÀI GÒN'
         when upper(coalesce(i."chi nhánh", 'VK')) in ('VK', 'VIỆT KIỀU')
              then 'Việt Kiều'
         when upper(coalesce(i."chi nhánh", 'VK')) = 'BẮC NINH'
              then 'VIỆN THẨM MỸ KANGNAM BẮC NINH'
         when upper(coalesce(i."chi nhánh", 'VK')) = 'HẢI PHÒNG'
              then 'VIỆN THẨM MỸ KANGNAM HẢI PHÒNG'
         when upper(coalesce(i."chi nhánh", 'VK')) = 'BUÔN MÊ THUỘT'
              then 'VIỆN THẨM MỸ KANGNAM BUÔN MA THUỘT'
         when upper(coalesce(i."chi nhánh", 'VK')) = 'ĐÀ NẴNG'
              then 'VIỆN THẨM MỸ KANGNAM ĐÀ NẴNG'
         when upper(coalesce(i."chi nhánh", 'VK')) = 'CẦN THƠ'
              then 'VIỆN THẨM MỸ KANGNAM CẦN THƠ'
         when upper(coalesce(i."chi nhánh", 'VK')) = 'NGHỆ AN'
              then 'VIỆN THẨM MỸ KANGNAM NGHỆ AN'
         when upper(coalesce(i."chi nhánh", 'VK')) = 'THÁI NGUYÊN'
              then 'VIỆN THẨM MỸ KANGNAM THÁI NGUYÊN'
         when upper(coalesce(i."chi nhánh", 'VK')) = 'THANH HÓA'
              then 'VIỆN THẨM MỸ KANGNAM THANH HÓA'
         when upper(coalesce(i."chi nhánh", 'VK')) = 'BÌNH DƯƠNG'
              then 'VIỆN THẨM MỸ KANGNAM BÌNH DƯƠNG'
         else upper(coalesce(i."chi nhánh", 'VK'))
    end                                                                         as chi_nhanh,
    case when mik."vùng" = 'Ho Chi Minh City' then 'SÀI GÒN'
         when mik."vùng" = 'Hanoi'            then 'Hà Nội'
         when coalesce(i."chi nhánh", 'VK') = 'VK' then 'Việt Kiều'
         when mik."vùng" = 'Da Nang'          then 'Thành phố Đà Nẵng'
         when mik."vùng" = 'Cần Thơ'          then 'Thành phố Cần Thơ'
         when mik."vùng" = 'Haiphong'         then 'Thành phố Hải Phòng'
         else 'Tỉnh ' || REGEXP_REPLACE(mik."vùng", '\s*Province$', '')
    end                                                                         as local_k,
    mik."người liên hệ qua nhắn tin mới"::text                                 as "Metric",
    'inbox'                                                                     as type_data
from (select distinct * from "new_product"."public"."m_inbox_kangnam") mik
left join lateral (
    select lka."chi nhánh"
    from "new_product"."public"."location_kangnam_adnet" lka
    where lka.tinh = mik."vùng" and mik."ngày"::timestamp >= lka.ngay_hh
    order by lka.ngay_hh desc limit 1
) i on true
left join "new_product"."public"."campaign_name_split" cns
       on upper(cns.campain_name_split) = upper(trim(split_part(mik."tên chiến dịch", '_', 2)))
where mik."người liên hệ qua nhắn tin mới" is not null
),  __dbt__cte__int_rmkd_tc as (
-- TC: Thành Công — khách đến cửa có tong_tien > 0 và vao_so = posted

select
    stks.ten_dv,
    stks.nguon_moi                                                                    as "Nguon",
    stks.nhom_nguon_moi                                                               as "Nhom_nguon",
    case when stks.nguon_moi like '%Facebook%' then 'FB'
         when stks.nguon_moi like '%Seo%'
           or stks.nguon_moi like '%Google%'
           or stks.nguon_moi like '%Hotline%' then 'Web'
         else 'Khác' end                                                              as kenh,
    stks.ngay_den_cua                                                                 as date,
    stks.nhom_dv,
    case when (case when stks.vk = 'marketing' then 'Việt Kiều' else stks.chi_nhanh end) = 'VIỆN THẨM MỸ KANGNAM BẠCH MAI'
              then 'BỆNH VIỆN KANGNAM HÀ NỘI'
         when (case when stks.vk = 'marketing' then 'Việt Kiều' else stks.chi_nhanh end)
              in ('BỆNH VIỆN KANGNAM NGUYỄN TRÃI', 'BỆNH VIỆN KANGNAM SÀI GÒN')
              then 'BỆNH VIỆN KANGNAM SÀI GÒN'
         else  (case when stks.vk = 'marketing' then 'Việt Kiều' else stks.chi_nhanh end)
    end                                                                               as chi_nhanh,
    case when rcs.name = 'Thành phố Hồ Chí Minh' then 'SÀI GÒN'
         when rcs.name = 'Thành phố Hà Nội'       then 'Hà Nội'
         when rcs.name is null                     then 'KXĐ'
         when rcs.code not like '%VN-%'            then 'Việt Kiều'
         else rcs.name end                                                            as local_k,
    stks.sdt                                                                          as "Metric",
    'TC'                                                                              as type_data
from __dbt__cte__stg_common_tongquan_khachhang stks
left join __dbt__cte__stg_rmkd_ecl cl on cl.id = stks.id
left join "new_product"."public"."res_country_state" rcs on rcs.id = cl.state_id and rcs.brand_etl = 1
where stks.thuong_hieu = 'Kangnam'
  and stks.ngay_den_cua >= '20230601'
  and stks.nhom_dv <> 'Sản Phẩm'
  and stks.nhom_dv is not null
  and stks.ngay_den_cua is not null
  and stks.tong_tien > 0
  and stks.vao_so = 'posted'
  and stks.date_time between '2022-01-01' and current_date
),  __dbt__cte__int_rmkd_cfb as (
-- CFB: Chi Phí Facebook rmkd (Intermediate)
with fb_raw as (
    select
        s.*,
        lka."chi nhánh"                                                                as chi_nhanh_lka
    from "new_product"."public"."stg_rmkd_fb_insight_v3" s
    left join lateral (
        select lka."chi nhánh"
        from "new_product"."public"."location_kangnam_adnet" lka
        where lka.tinh = s.vung and s.ngay_chi_phi >= lka.ngay_hh
        order by lka.ngay_hh desc limit 1
    ) lka on true
)

select
    'DV'                                                                              as ten_dv,
    'CP'                                                                              as "Nguon",
    'CP'                                                                              as "Nhom_nguon",
    'FB'                                                                              as kenh,
    m.ngay_chi_phi                                                                    as date,
    cns.nhom_dv,
    case when upper(coalesce(m.chi_nhanh_lka, 'Việt Kiều')) in ('HCM', 'HỒ CHÍ MINH')
              then 'BỆNH VIỆN KANGNAM SÀI GÒN'
         when upper(coalesce(m.chi_nhanh_lka, 'Việt Kiều')) = 'HÀ NỘI'
              then 'BỆNH VIỆN KANGNAM HÀ NỘI'
         when coalesce(m.chi_nhanh_lka, 'Việt Kiều') = 'Việt Kiều'
              then 'Việt Kiều'
         when upper(coalesce(m.chi_nhanh_lka, 'Việt Kiều')) = 'BẮC NINH'
              then 'VIỆN THẨM MỸ KANGNAM BẮC NINH'
         when upper(coalesce(m.chi_nhanh_lka, 'Việt Kiều')) = 'HẢI PHÒNG'
              then 'VIỆN THẨM MỸ KANGNAM HẢI PHÒNG'
         when upper(coalesce(m.chi_nhanh_lka, 'Việt Kiều')) = 'BUÔN MÊ THUỘT'
              then 'VIỆN THẨM MỸ KANGNAM BUÔN MA THUỘT'
         when upper(coalesce(m.chi_nhanh_lka, 'Việt Kiều')) = 'ĐÀ NẴNG'
              then 'VIỆN THẨM MỸ KANGNAM ĐÀ NẴNG'
         when upper(coalesce(m.chi_nhanh_lka, 'Việt Kiều')) = 'CẦN THƠ'
              then 'VIỆN THẨM MỸ KANGNAM CẦN THƠ'
         when upper(coalesce(m.chi_nhanh_lka, 'Việt Kiều')) = 'NGHỆ AN'
              then 'VIỆN THẨM MỸ KANGNAM NGHỆ AN'
         when upper(coalesce(m.chi_nhanh_lka, 'Việt Kiều')) = 'THÁI NGUYÊN'
              then 'VIỆN THẨM MỸ KANGNAM THÁI NGUYÊN'
         when upper(coalesce(m.chi_nhanh_lka, 'Việt Kiều')) = 'THANH HÓA'
              then 'VIỆN THẨM MỸ KANGNAM THANH HÓA'
         when upper(coalesce(m.chi_nhanh_lka, 'Việt Kiều')) = 'BÌNH DƯƠNG'
              then 'VIỆN THẨM MỸ KANGNAM BÌNH DƯƠNG'
         when upper(coalesce(m.chi_nhanh_lka, 'Việt Kiều')) = 'VINH'
              then 'VIỆN THẨM MỸ KANGNAM VINH'
         else coalesce(m.chi_nhanh_lka, 'Việt Kiều')
    end                                                                               as chi_nhanh,
    case when m.vung = 'Ho Chi Minh City' then 'SÀI GÒN'
         when m.vung = 'Hanoi'            then 'Hà Nội'
         when coalesce(m.chi_nhanh_lka, 'Việt Kiều') = 'Việt Kiều' then 'Việt Kiều'
         when m.vung = 'Da Nang'          then 'Thành phố Đà Nẵng'
         when m.vung = 'Cần Thơ'          then 'Thành phố Cần Thơ'
         when m.vung = 'Haiphong'         then 'Thành phố Hải Phòng'
         else 'Tỉnh ' || REGEXP_REPLACE(m.vung, '\s*Province$', '')
    end                                                                               as local_k,
    m.chi_phi::text                                                                   as "Metric",
    m.type_data
from fb_raw m
left join "new_product"."public"."campaign_name_split" cns
       on upper(cns.campain_name_split) = upper(trim(split_part(m.camp_name, '_', 2)))
where trim(split_part(m.camp_name, '_', 2)) is not null
),  __dbt__cte__int_rmkd_bk as (
-- BK: Booking HL — loai_ban_ghi=2, date dùng ngay_hl

select
    stks.ten_dv,
    stks.nguon_moi                                                                    as "Nguon",
    stks.nhom_nguon_moi                                                               as "Nhom_nguon",
    case when stks.nguon_moi like '%Facebook%' then 'FB'
         when stks.nguon_moi like '%Seo%'
           or stks.nguon_moi like '%Google%'
           or stks.nguon_moi like '%Hotline%' then 'Web'
         else 'Khác' end                                                              as kenh,
    stks.ngay_hl                                                                      as date,
    stks.nhom_dv,
    case when (case when stks.vk = 'marketing' then 'Việt Kiều' else stks.chi_nhanh end) = 'VIỆN THẨM MỸ KANGNAM BẠCH MAI'
              then 'BỆNH VIỆN KANGNAM HÀ NỘI'
         when (case when stks.vk = 'marketing' then 'Việt Kiều' else stks.chi_nhanh end)
              in ('BỆNH VIỆN KANGNAM NGUYỄN TRÃI', 'BỆNH VIỆN KANGNAM SÀI GÒN')
              then 'BỆNH VIỆN KANGNAM SÀI GÒN'
         else  (case when stks.vk = 'marketing' then 'Việt Kiều' else stks.chi_nhanh end)
    end                                                                               as chi_nhanh,
    case when rcs.name = 'Thành phố Hồ Chí Minh' then 'SÀI GÒN'
         when rcs.name = 'Thành phố Hà Nội'       then 'Hà Nội'
         when rcs.name is null                     then 'KXĐ'
         when rcs.code not like '%VN-%'            then 'Việt Kiều'
         else rcs.name end                                                            as local_k,
    stks.sdt                                                                          as "Metric",
    'BKHL'                                                                            as type_data
from __dbt__cte__stg_common_tongquan_khachhang stks
left join lateral (
    select b.brand_id
    from "new_product"."public"."res_company_trans_field" b
    where b.id = stks.chinhanhphanquyen
      and date(b.expiration_date) >= date(stks.ngay_hl)
    limit 1
) cn on true
left join __dbt__cte__stg_rmkd_ecl cl on cl.id = stks.id
left join "new_product"."public"."res_country_state" rcs on rcs.id = cl.state_id and rcs.brand_etl = 1
where cn.brand_id = 1
  and stks.loai_ban_ghi = 2
  and stks.nhom_dv <> 'Sản Phẩm'
  and stks.nhom_dv is not null
  and stks.ngay_tao is not null
  and stks.date_time between '2022-01-01' and current_date
),  __dbt__cte__int_rmkd_hl as (
-- HL: Hẹn Lịch — bản ghi loai_ban_ghi=2, lọc theo date_time

select
    stks.ten_dv,
    stks.nguon_moi                                                                    as "Nguon",
    stks.nhom_nguon_moi                                                               as "Nhom_nguon",
    case when stks.nguon_moi like '%Facebook%' then 'FB'
         when stks.nguon_moi like '%Seo%'
           or stks.nguon_moi like '%Google%'
           or stks.nguon_moi like '%Hotline%' then 'Web'
         else 'Khác' end                                                              as kenh,
    stks.ngay_tao                                                                     as date,
    stks.nhom_dv,
    case when (case when stks.vk = 'marketing' then 'Việt Kiều' else stks.chi_nhanh end) = 'VIỆN THẨM MỸ KANGNAM BẠCH MAI'
              then 'BỆNH VIỆN KANGNAM HÀ NỘI'
         when (case when stks.vk = 'marketing' then 'Việt Kiều' else stks.chi_nhanh end)
              in ('BỆNH VIỆN KANGNAM NGUYỄN TRÃI', 'BỆNH VIỆN KANGNAM SÀI GÒN')
              then 'BỆNH VIỆN KANGNAM SÀI GÒN'
         else  (case when stks.vk = 'marketing' then 'Việt Kiều' else stks.chi_nhanh end)
    end                                                                               as chi_nhanh,
    case when rcs.name = 'Thành phố Hồ Chí Minh' then 'SÀI GÒN'
         when rcs.name = 'Thành phố Hà Nội'       then 'Hà Nội'
         when rcs.name is null                     then 'KXĐ'
         when rcs.code not like '%VN-%'            then 'Việt Kiều'
         else rcs.name end                                                            as local_k,
    stks.sdt                                                                          as "Metric",
    'HL'                                                                              as type_data
from __dbt__cte__stg_common_tongquan_khachhang stks
left join lateral (
    select b.brand_id
    from "new_product"."public"."res_company_trans_field" b
    where b.id = stks.chinhanhphanquyen
      and date(b.expiration_date) >= date(stks.ngay_tao)
    limit 1
) cn on true
left join __dbt__cte__stg_rmkd_ecl cl on cl.id = stks.id
left join "new_product"."public"."res_country_state" rcs on rcs.id = cl.state_id and rcs.brand_etl = 1
where cn.brand_id = 1
  and stks.loai_ban_ghi = 2
  and stks.nhom_dv <> 'Sản Phẩm'
  and stks.nhom_dv is not null
  and stks.ngay_tao is not null
  and stks.date_time between '2022-01-01' and current_date
), report as (
    select * from __dbt__cte__int_rmkd_dc
    union all
    select * from __dbt__cte__int_rmkd_ds
    union all
    select * from __dbt__cte__int_rmkd_lead
    union all
    select * from __dbt__cte__int_rmkd_inbox
    union all
    select * from __dbt__cte__int_rmkd_tc
    union all
    select * from __dbt__cte__int_rmkd_cfb
    union all
    select * from __dbt__cte__int_rmkd_bk
    union all
    select * from __dbt__cte__int_rmkd_hl
),

re_map as (
    select *,
        case when local_k ilike '%thành phố%' then regexp_replace(local_k, '^Thành phố\s*', '')
             when local_k ilike '%tỉnh%'      then regexp_replace(local_k, '^Tỉnh\s*', '')
             when local_k like '%Bà Rịa%'     then 'Bà Rịa – Vũng Tàu'
             when local_k ilike '%việt kiều%' then 'VIỆT KIỀU'
             else local_k
        end as tinh_noi
    from report
)

select
    r.*,
    case when r.tinh_noi = 'Bà Rịa - Vũng Tàu'       then 'Hồ Chí Minh và lân cận'
         when r.tinh_noi in ('Lào Cai', 'Yên Bái')    then 'Miền Bắc Mở Rộng'
         when r.tinh_noi = 'Thừa Thiên - Huế'         then 'Đà nẵng lân cận'
         when r.tinh_noi = 'KXĐ'                       then 'KXĐ'
         else grm.region
    end as region
from re_map r
left join "new_product"."public"."ggs_region_map" grm on grm.location = r.tinh_noi
where r.date >= '20240101'