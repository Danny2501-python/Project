-- =============================================================================
-- stg_frmack_crm_base  (Pass 2.1 + 2.4)
-- =============================================================================
WITH  __dbt__cte__stg_common_tongquan_khachhang as (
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
),  __dbt__cte__stg_dv_khach_hang_quan_tam as (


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
), x AS (
    SELECT
        stks.thu_tu,
        stks.kh_cu_moi,
        CASE WHEN stks.vk = 'expat' THEN 'exp' ELSE stks.vk END AS vk,
        stks.ten_khach,
        stks.line_id,
        stks.id,
        stks.ma_kh,
        stks.sdt,
        stks.ngay_den_cua,
        stks.loai_ban_ghi,
        stks.ngay_tao,
        stks.ngay_dc,
        stks.ngay_hl,
        stks.ngay_tt,
        stks.date_time,
        stks.ma_booking,
        stks.nhan_vien,
        stks.doanh_so,
        stks.tong_tien,
        stks.vao_so,
        stks.trang_thai,
        stks.line_tt,
        stks.phan_loai_khach,
        stks.loai_bk,
        stks.thuong_hieu,
        stks.nhom_dv,
        stks.ten_dv,
        stks.chi_nhanh,
        stks.chinhanhphanquyen,
        stks.phong_ban_nguoi_tao,
        stks.nguon_moi,
        stks.nhom_nguon_moi,
        stks.nguon_bk_id,
        stks.id_dv,
        stks.ma_phieu,
        stks.fk,
        stks.tien_ap,
        stks.reason_cancel_booking,
        -- [Sửa 2026-08-31 — xem README.md mục 20] Ưu tiên channel/utm_source THẬT của
        -- ticket (ctsd) trước khi fallback về text-match trên nguon_moi — tránh 2 lỗi:
        -- (1) Google Ads Search/Display trả phí bị rơi vào 'Khác' vì nguon_moi='MD - Search'
        --     không chứa chữ "Google", và ctsd.source_name có chứa 'utm_source' nên trượt
        --     luôn nhánh fallback SEO cũ;
        -- (2) ticket channel='Web' (SEO/Google Ads thật) nhưng nguon_moi bị gán nhầm
        --     Facebook... vẫn bị tính vào kênh đó thay vì Web.
        -- [Sửa 2026-08-31 — xem README.md mục 21] Chặn RIÊNG nhóm "Cộng đồng"
        -- (Tiktok/Zalo/Youtube/Phát triển cộng đồng) về thẳng 'Khác' TRƯỚC khi xét
        -- channel/utm_source — an toàn cho các sheet/tính toán khác lỡ đọc thẳng cột
        -- `kenh` (không qua công thức "Platform kênh" của Tableau, vốn đã tách nhóm
        -- này ra thành 'Cộng đồng' bằng điều kiện riêng trên Nguon) — tránh trường hợp
        -- ticket của nhóm này đi qua channel='Web' bị gộp nhầm vào Web/Web - SEO.
        CASE WHEN stks.nguon_moi IN ('MD - Tiktok','MD - Zalo','MKT_Zalo','MD - Youtube',
                                      'MD - Phát triển cộng đồng (Seeding)','MD - Phát triển cộng đồng')
                  THEN 'Khác'
                  WHEN ctsd.utm_source ILIKE '%chat%gpt%'
                        THEN 'AI'
             WHEN ctsd.channel ILIKE 'web'
                  AND (ctsd.utm_source ILIKE '%google%search%' OR ctsd.utm_source ILIKE '%google%display%')
                  THEN 'Web'
             WHEN ctsd.channel ILIKE 'web' AND ctsd.source_name ILIKE '%Web%'       THEN 'Web - SEO'
             WHEN stks.nguon_moi ~~ '%Facebook%' THEN 'FB'
             WHEN stks.nguon_moi ~~ '%Seo%'      THEN 'Web'
             WHEN stks.nguon_moi ~~ '%Google%'   THEN 'Web'
             WHEN stks.nguon_moi ~~ '%Hotline%'  THEN 'Web'
             ELSE 'Khác'
        END                                                  AS kenh,
        CASE WHEN rcs.name = 'Thành phố Hồ Chí Minh' THEN 'SÀI GÒN'
             WHEN rcs.name = 'Thành phố Hà Nội'       THEN 'Hà Nội'
             WHEN rcs.name IS NULL                      THEN 'KXĐ'
             WHEN rcs.code NOT LIKE '%VN-%'             THEN 'VIỆT KIỀU'
             ELSE rcs.name
        END                                                  AS local_k,
        rc.name                                              AS quoc_gia,
        cl.ticket_id, SUBSTRING(cta.ad_id_value FROM '\d+') AS ad_id,
        dkq.first_product_group AS nhom_dv_KH_quan_tam,
        dkq.first_product_category AS nhom_dv_KH_quan_tam_goc,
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
        END AS nhom_dv_chinh_booking,
        COALESCE(us.name, monm.new_source_name) AS nguon_moi_v2,
        cat.name AS nhom_nguon_moi_v2
    FROM __dbt__cte__stg_common_tongquan_khachhang stks
    JOIN "new_product"."public"."crm_lead" cl
      ON cl.id = stks.id AND cl.brand_etl = 1
      -- KHÔNG lọc cl.create_by_department IS NOT NULL ở đây nữa — xem mục 19
      -- README.md: điều kiện này loại nhầm toàn bộ lead nguồn "Tái khai thác"
      -- (create_by_department luôn NULL cho nhóm này) ra khỏi model.
    LEFT JOIN "new_product"."public"."res_country_state" rcs
      ON rcs.id = cl.state_id  AND rcs.brand_etl = 1
    LEFT JOIN "new_product"."public"."res_country" rc
      ON rc.id  = cl.country_id AND rc.brand_etl = 1
     LEFT JOIN "new_product"."public"."cs_ticket_api" cta
      ON cta.ticket_id  = cl.ticket_id AND cta.brand_id = 1
    left join "new_product"."public"."cs_ticket_source_api" cts
      on cts.ticket_id = cta.ticket_id 
    left join "new_product"."public"."cs_ticket_source_detail_api" ctsd
      on ctsd.id = cts.ticket_source_detail_id
     LEFT JOIN __dbt__cte__stg_dv_khach_hang_quan_tam dkq
      ON dkq.crm_id = cl.id AND dkq.brand_etl = cl.brand_etl
     LEFT JOIN __dbt__cte__stg_booking_nhom_dich_vu_chinh sbn
      ON sbn.crm_id = cl.id AND sbn.brand_etl = cl.brand_etl
     LEFT JOIN "new_product"."public"."utm_source" us
      ON us.id = cl.new_source_id AND us.brand_id = cl.brand_etl
     -- Fallback khi crm_lead.new_source_id NULL: suy ra nguồn mới từ nguồn cũ
     -- (cl.source_id) qua bảng mapping master_data.m_utm_source_old_new_map.
     -- LATERAL + ORDER BY new_source_id LIMIT 1 để tránh fan-out — 3 old_source_id
     -- trong bảng mapping map sang >1 new_source_id (xem LOGIC.md/README.md), nếu
     -- JOIN thẳng sẽ nhân dòng lead.
     LEFT JOIN LATERAL (
        SELECT new_source_name, new_source_category_id
        FROM "new_product"."public"."m_utm_source_old_new_map" m
        WHERE m.old_source_id = cl.source_id AND m.brand_etl = cl.brand_etl
          AND cl.new_source_id IS NULL
        ORDER BY m.new_source_id
        LIMIT 1
     ) monm ON TRUE
     LEFT JOIN "new_product"."public"."crm_category_source" cat
      ON cat.id = COALESCE(us.category_id, monm.new_source_category_id) AND cat.brand_etl = cl.brand_etl
),
kh AS (
    SELECT x.*,
           CASE WHEN x.ngay_den_cua IS NOT NULL THEN x.sdt ELSE NULL END AS den_cua,
           CASE WHEN x.vk = 'marketing'   THEN 'VIỆT KIỀU'
                WHEN x.vk = 'mkt_oversea'  THEN 'QUỐC TẾ'
                ELSE x.chi_nhanh
           END AS chi_nhanh_sm
    FROM x
)
SELECT kh.*,
       kh.nguon_moi         AS "Nguon",
       kh.nhom_nguon_moi    AS "Nhom_nguon",
       CASE WHEN kh.chi_nhanh_sm = 'VIỆN THẨM MỸ KANGNAM BẠCH MAI'  THEN 'BỆNH VIỆN KANGNAM HÀ NỘI'
            WHEN kh.chi_nhanh_sm = 'BỆNH VIỆN KANGNAM NGUYỄN TRÃI'   THEN 'BỆNH VIỆN KANGNAM SÀI GÒN'
            WHEN kh.chi_nhanh_sm = 'BỆNH VIỆN KANGNAM SÀI GÒN'       THEN 'BỆNH VIỆN KANGNAM SÀI GÒN'
            ELSE kh.chi_nhanh_sm
       END AS chi_nhanh_new
FROM kh