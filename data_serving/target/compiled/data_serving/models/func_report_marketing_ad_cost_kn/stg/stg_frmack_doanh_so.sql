-- =============================================================================
-- stg_frmack_doanh_so  (Pass 8)
-- Revenue data with chi_nhanh remap and local_k same formula as CRM.
-- =============================================================================
WITH  __dbt__cte__stg_dv_khach_hang_quan_tam as (


WITH cline as (
    SELECT 
        cl.id as crm_id,
        cl.code_customer,
        cln.brand_etl,
        cln.id as cline_id,
        cln.stage,ss.source as source,ss.category_source_code,
        CASE
            WHEN cl.customer_come = 'yes' then cl.arrival_date + interval '7 hours'
            else cl.booking_date + interval '7 hours'
        END as booking_report_date,
        cln.create_date + interval '7 hours' as cline_created_date,
        -- [Đã điều chỉnh 2026-08-05] Trước đây tự tính CASE WHEN riêng (9 nhóm, có tiền tố số) --
        -- đổi sang lấy THẲNG sp.product_group (đã bake sẵn trong view_stag_products, dùng chung
        -- cho toàn bộ hệ thống, kể cả sandbox view_stag_crm_lead_first_product_group). Đã verify
        -- view_stag_products trên new_product và staging_sci (sandbox) giống hệt nhau 100% (kể cả
        -- đoạn CASE này) -- lấy trực tiếp từ đây đảm bảo khớp sandbox tuyệt đối, không cần tự
        -- duy trì bản sao CASE dễ trôi (drift) theo thời gian. Nhãn đổi từ "1.MẮT"/"8.BEAUTY & SPA"
        -- (tiền tố số cũ) sang đúng nhãn sp.product_group ("PTTM MẮT"/"BEAUTY & SPA"/"SẢN PHẨM"...).
        sp.product_group,
        -- Danh mục gốc (CHƯA gom nhóm qua CASE WHEN) của sp.product_group — input thô của
        -- view_stag_products, dùng cho cột "dịch vụ KH quan tâm ban đầu chưa gom nhóm".
        sp.product_category
    FROM "new_product"."public"."crm_line" cln
        left join "new_product"."public"."crm_lead" cl on cl.id = cln.crm_id and cl.brand_etl = cln.brand_etl
        left join "new_product"."public"."stag_sources" ss on ss.old_id = cl.source_id and ss.brand_id = cl.brand_etl
        left join "new_product"."public"."view_stag_products" sp on sp.product_id = cln.product_id and sp.brand_etl = cln.brand_etl
),cline_rank as (
-- [Đã điều chỉnh 2026-08-05] Thêm cline_id làm tiêu chí phụ -- nhiều cline cùng booking có thể
-- có cline_created_date GIỐNG HỆT NHAU (insert cùng batch), thiếu tie-break khiến ROW_NUMBER()
-- chọn ngẫu nhiên dòng "đầu tiên" giữa các lần chạy (xem common/knowledge.md mục 3).
SELECT cl.*,ROW_NUMBER() OVER (PARTITION BY cl.crm_id ORDER BY cl.cline_created_date, cl.cline_id) as cus_bk_line_order
FROM cline cl
)
SELECT 
    cr.crm_id,
    cr.code_customer,
    cr.source,cr.category_source_code,
    cr.brand_etl,
    cr.booking_report_date,
    cr.product_group as first_product_group,
    cr.product_category as first_product_category
from cline_rank cr
where cr.cus_bk_line_order = 1
),  __dbt__cte__stg_booking_nhom_dich_vu_chinh as (


-- Chỉ tính brand_etl = 1 (thương hiệu Kangnam).
--
-- [Đổi 2026-08-05] Khớp lại logic theo view_stag_crm_lead_first_product_group bên DB sandbox
-- (staging_sci @ 10.10.10.226):
--
--   SELECT DISTINCT ON (cl.id) cl.id AS crm_id, ..., sp.product_group AS first_product_group
--   FROM crm_line cln
--       LEFT JOIN crm_lead cl ON cl.id = cln.crm_id AND cl.brand_etl = cln.brand_etl
--       LEFT JOIN view_stag_products sp ON sp.product_id = cln.product_id AND sp.brand_etl = cln.brand_etl
--   ORDER BY cl.id, cln.id
--
-- Bỏ hẳn 3 tầng ưu tiên cũ (crm_lead_product_category_rel / custom field 9794 / fallback cline
-- theo create_date) -- chuyển sang ĐÚNG 1 nguồn duy nhất giống sandbox: cline có `cln.id` NHỎ
-- NHẤT trong booking (không phải cline_created_date sớm nhất -- 2 tiêu chí có thể cho kết quả
-- khác nhau nếu id không tăng đúng theo thứ tự tạo, nhưng đây là đúng logic sandbox đang dùng).
--
-- `nhom_dich_vu_chinh` = `view_stag_products.product_group` -- nhãn ĐÃ PHÂN NHÓM SẴN (không phải
-- category thô như bản trước), lấy trực tiếp từ CASE WHEN đã bake sẵn trong view_stag_products:
--   SẢN PHẨM / BEAUTY & SPA / PTTM HÀM MẶT / WELLNESS / BÉO ĐA CHUYÊN KHOA / PTTM MẮT / PTTM MŨI /
--   CẤY MỠ / PTTM NGỰC/MÔNG / DỊCH VỤ KHÁC
-- (đã verify: view_stag_products trên new_product và staging_sci (sandbox) giống hệt nhau 100%,
-- kể cả đoạn CASE này).
--
-- `his_service_type`/`business_line` giờ lấy TRỰC TIẾP từ đúng dòng view_stag_products đã join
-- (không cần join phụ sang stag_products_dbt theo product_ctg_id/mode như bản trước -- vì giờ chỉ
-- có 1 nguồn duy nhất, không còn tình huống 1 category ứng với nhiều his_service_type khác nhau
-- cần chọn mode).
--
-- Phạm vi `brand_etl = 1`: sandbox view không filter brand (tính cho mọi brand), nhưng model này
-- vẫn giữ filter `brand_etl = 1` theo đúng quy ước chung của các model trong `common/` (chỉ tính
-- Kangnam) -- không phải sai lệch logic, chỉ là thu hẹp phạm vi tính toán.

SELECT DISTINCT ON (cl.id)
    cl.id AS crm_id,
    cln.brand_etl,
    sp.product_group AS nhom_dich_vu_chinh,
    sp.product_ctg_id AS product_category_id,
    sp.his_service_type,
    CASE
        WHEN sp.his_service_type = 'Surgery' then 'PTTM'
        WHEN sp.his_service_type IN ('Spa','Laser','Card') then 'Beauty & Spa'
        WHEN sp.his_service_type = 'Odontology' then 'Nha khoa'
        WHEN sp.his_service_type = 'wellness' then 'Wellness'
        WHEN sp.his_service_type = 'weight_loss' then 'Weight Loss'
        WHEN sp.his_service_type IS NOT NULL then 'Khác'
        ELSE NULL
    END as business_line
FROM "new_product"."public"."crm_line" cln
    LEFT JOIN "new_product"."public"."crm_lead" cl ON cl.id = cln.crm_id AND cl.brand_etl = cln.brand_etl
    LEFT JOIN "new_product"."public"."view_stag_products" sp ON sp.product_id = cln.product_id AND sp.brand_etl = cln.brand_etl
WHERE cln.brand_etl = 1
ORDER BY cl.id, cln.id
), a AS (
    SELECT
        CASE 
              WHEN cl3.overseas_vietnamese = 'expat' THEN 'exp' 
              ELSE cl3.overseas_vietnamese 
        END                                            AS vk,
        sp.product                                     AS ten_dv,
        ss.source                                      AS nguon,
        ss.category_source                             AS nhom_nguon,
        -- [Sửa 2026-08-31 — xem README.md mục 20] Đồng bộ với stg_frmack_crm_base.sql:
        -- ưu tiên channel/utm_source thật của ticket (ctsd) trước khi fallback text-match
        -- trên ss.source.
        -- [Sửa 2026-08-31 — xem README.md mục 21] Chặn riêng nhóm "Cộng đồng" về 'Khác'
        -- trước khi xét channel/utm_source — xem giải thích đầy đủ ở stg_frmack_crm_base.sql.
        CASE WHEN ss.source IN ('MD - Tiktok','MD - Zalo','MKT_Zalo','MD - Youtube',
                                  'MD - Phát triển cộng đồng (Seeding)','MD - Phát triển cộng đồng')
                  THEN 'Khác'
                 WHEN ctsd.utm_source ILIKE '%chat%gpt%'
                        THEN 'AI'
                 WHEN ctsd.channel ILIKE 'web'
                  AND (ctsd.utm_source ILIKE '%google%search%' OR ctsd.utm_source ILIKE '%google%display%')
                  THEN 'Web'
             WHEN ctsd.channel ILIKE 'web' AND ctsd.source_name ILIKE '%Web%'       THEN 'Web - SEO'
             WHEN ss.source ~~ '%Facebook%' THEN 'FB'
             WHEN ss.source ~~ '%Seo%'      THEN 'Web'
             WHEN ss.source ~~ '%Google%'   THEN 'Web'
             WHEN ss.source ~~ '%Hotline%'  THEN 'Web'
             ELSE 'Khác'
        END                                            AS kenh,
        std.payment_date                               AS ngay,
        mrc.name                                       AS chi_nhanh_raw,
        std.payment                                    AS doanh_so,
        sp.product_category                            AS nhom_dv,
        CASE WHEN rcs.name = 'Thành phố Hồ Chí Minh' THEN 'SÀI GÒN'
             WHEN rcs.name = 'Thành phố Hà Nội'       THEN 'Hà Nội'
             WHEN rcs.name IS NULL                      THEN 'KXĐ'
             WHEN rcs.code NOT LIKE '%VN-%'             THEN 'VIỆT KIỀU'
             ELSE rcs.name
        END                                            AS local_k,
        rc.name                                        AS quoc_gia,
        cl3.ticket_id,
        dkq.first_product_group                        AS nhom_dv_KH_quan_tam,
        dkq.first_product_category                     AS nhom_dv_KH_quan_tam_goc,
        CASE
            WHEN sbn.nhom_dich_vu_chinh IS NULL THEN NULL
            WHEN sbn.nhom_dich_vu_chinh = 'BEAUTY & SPA' THEN '8.BEAUTY & SPA'
            WHEN sbn.nhom_dich_vu_chinh = 'PTTM HÀM MẶT' THEN '3.HÀM MẶT/NHA KHOA'
            WHEN sbn.nhom_dich_vu_chinh = 'WELLNESS' THEN '9.WELLNESS'
            WHEN sbn.nhom_dich_vu_chinh = 'BÉO ĐA CHUYÊN KHOA' THEN '7.BÉO ĐA CHUYÊN KHOA'
            WHEN sbn.nhom_dich_vu_chinh = 'PTTM MẮT' THEN '1.MẮT'
            WHEN sbn.nhom_dich_vu_chinh = 'PTTM MŨI' THEN '2.MŨI'
            WHEN sbn.nhom_dich_vu_chinh = 'CẤY MỠ' THEN '5.CẤY MỠ'
            WHEN sbn.nhom_dich_vu_chinh = 'PTTM NGỰC/MÔNG' THEN '4.NGỰC/MÔNG'
            ELSE '6.DỊCH VỤ KHÁC'
        END                                              AS nhom_dv_chinh_booking,
        COALESCE(us.name, monm.new_source_name)         AS nguon_moi_v2,
        cat.name                                        AS nhom_nguon_moi_v2
    FROM "new_product"."public"."stag_payment_transfer" std
    LEFT JOIN "new_product"."public"."crm_lead" cl3
           ON std.crm_id = cl3.id AND std.brand_etl = cl3.brand_etl
    left join "new_product"."public"."cs_ticket_source_api" cts
      on cts.ticket_id = cl3.ticket_id 
    left join "new_product"."public"."cs_ticket_source_detail_api" ctsd
      on ctsd.id = cts.ticket_source_detail_id
    LEFT JOIN "new_product"."public"."res_country_state" rcs
           ON rcs.id = cl3.state_id  AND rcs.brand_etl = 1
    LEFT JOIN "new_product"."public"."res_country" rc
           ON rc.id  = cl3.country_id AND rc.brand_etl = 1
    LEFT JOIN "new_product"."public"."view_stag_products" sp
           ON sp.product_id = std.product_id AND sp.brand_etl = std.brand_etl
    LEFT JOIN "new_product"."public"."stag_sources" ss
           ON ss.old_id = cl3.source_id::double precision
    LEFT JOIN "new_product"."public"."m_res_company" mrc
           ON mrc.id = std.company_id AND mrc.brand_etl = 1
    LEFT JOIN __dbt__cte__stg_dv_khach_hang_quan_tam dkq
           ON dkq.crm_id = cl3.id AND dkq.brand_etl = cl3.brand_etl
    LEFT JOIN __dbt__cte__stg_booking_nhom_dich_vu_chinh sbn
           ON sbn.crm_id = cl3.id AND sbn.brand_etl = cl3.brand_etl
    LEFT JOIN "new_product"."public"."utm_source" us
           ON us.id = cl3.new_source_id AND us.brand_id = cl3.brand_etl
    -- Fallback khi crm_lead.new_source_id NULL — xem stg_frmack_crm_base.sql
    -- cho giải thích đầy đủ về gotcha fan-out và bảng mapping dùng chung.
    LEFT JOIN LATERAL (
        SELECT new_source_name, new_source_category_id
        FROM "new_product"."public"."m_utm_source_old_new_map" m
        WHERE m.old_source_id = cl3.source_id AND m.brand_etl = cl3.brand_etl
          AND cl3.new_source_id IS NULL
        ORDER BY m.new_source_id
        LIMIT 1
    ) monm ON TRUE
    LEFT JOIN "new_product"."public"."crm_category_source" cat
           ON cat.id = COALESCE(us.category_id, monm.new_source_category_id) AND cat.brand_etl = cl3.brand_etl
    WHERE std.brand_etl = 1
      AND std.payment_date::date >= '2025-08-01'::date
)
SELECT
    a.vk,
    a.ten_dv,
    a.nguon,
    a.nhom_nguon,
    a.kenh,
    a.ngay,
    a.nhom_dv,
    CASE WHEN a.vk = 'marketing'
             THEN 'VIỆT KIỀU'
         WHEN a.chi_nhanh_raw = 'VIỆN THẨM MỸ KANGNAM BẠCH MAI'
          AND a.vk NOT IN ('marketing','mkt_oversea')
             THEN 'BỆNH VIỆN KANGNAM HÀ NỘI'
         WHEN a.chi_nhanh_raw = 'BỆNH VIỆN KANGNAM NGUYỄN TRÃI'
          AND a.vk NOT IN ('marketing','mkt_oversea')
             THEN 'BỆNH VIỆN KANGNAM SÀI GÒN'
         WHEN a.chi_nhanh_raw = 'BỆNH VIỆN KANGNAM SÀI GÒN'
          AND a.vk NOT IN ('marketing','mkt_oversea')
             THEN 'BỆNH VIỆN KANGNAM SÀI GÒN'
         WHEN a.vk = 'mkt_oversea'
             THEN 'QUỐC TẾ'
         ELSE a.chi_nhanh_raw
    END                       AS chi_nhanh,
    a.local_k,
    a.quoc_gia,
    a.doanh_so::text          AS metric,
    'DS'::text                AS type_data,
    a.ticket_id,SUBSTRING(cta.ad_id_value FROM '\d+') AS ad_id,
    a.nhom_dv_KH_quan_tam,
    a.nhom_dv_KH_quan_tam_goc,
    a.nhom_dv_chinh_booking,
    a.nguon_moi_v2,
    a.nhom_nguon_moi_v2
FROM a
LEFT JOIN "new_product"."public"."cs_ticket_api" cta
       ON cta.ticket_id = a.ticket_id AND cta.brand_id = 1