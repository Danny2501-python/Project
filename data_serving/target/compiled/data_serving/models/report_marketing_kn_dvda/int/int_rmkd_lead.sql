with __dbt__cte__stg_common_tongquan_khachhang as (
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
) -- Lead: khách tạo mới có trạng thái tiềm năng/tham khảo/đặt lịch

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