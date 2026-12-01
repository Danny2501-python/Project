
with __dbt__cte__int_frmack_fb_cost as (
-- =============================================================================
-- int_frmack_fb_cost  (Pass 1.2)
-- Facebook cost with full campaign mapping, chi_nhanh and local_k.
-- Reads from stg_frmack_fb_insight.
-- =============================================================================
-- =============================================================================

WITH fb AS (
    SELECT
        CASE WHEN s.cn ILIKE '%Hai Ngoai%' or s.cn = 'vki' THEN 'VIỆT KIỀU'
             WHEN s.cn ILIKE '%QUOC TE%' or s.cn = 'qte'  THEN 'QUỐC TẾ'
             WHEN s.cn IN ('exp','expat')  THEN 'exp'
             ELSE 'no'
        END                                                        AS vk,
        s.camp_name, s.ngay_chi_phi, s.vung, s.type_data,
        s.page_id, s.account_fb, s.chi_phi, s.actor_code, s.nhom_dv_muc_tieu_code,
        CASE 
            WHEN s.chi_nhanh_no_camp IS NULL AND (s.cn     ILIKE '%QUOC TE%' or s.cn = 'qte') THEN 'QUỐC TẾ'
            WHEN s.chi_nhanh_no_camp IS NULL AND ((s.cn NOT ILIKE '%QUOC TE%' and s.cn <> 'qte') or s.cn = 'vki') THEN 'VIỆT KIỀU'
            ELSE s.chi_nhanh_no_camp
        END                                                        AS chi_nhanh_inter,
        CASE WHEN cns.nhom_dv IS NULL THEN cns2.nhom_dv
             ELSE cns.nhom_dv
        END                                                        AS nhom_dv_sys,
        fc.country_name_vn,fc.continent_vn
    FROM "new_product"."public"."stg_fb_insight_full" s
    LEFT JOIN LATERAL (
        SELECT nhom_dv FROM "new_product"."public"."campaign_name_split"
        WHERE UPPER(campain_name_split) = UPPER(s.nhom_dv) LIMIT 1
    ) cns  ON TRUE
    LEFT JOIN LATERAL (
        SELECT nhom_dv FROM "new_product"."public"."campaign_name_split"
        WHERE UPPER(campain_name_split) = (s.nhom_dv2) LIMIT 1
    ) cns2 ON TRUE
    LEFT JOIN "new_product"."public"."fb_country_code_mapping" fc on fc.country_code = s.country
)
SELECT
    fb.camp_name,
    fb.vk,
    'DV'::text  AS ten_dv,
    'CP'::text  AS nguon,
    'CP'::text  AS nhom_nguon,
    'FB'::text  AS kenh,
    fb.ngay_chi_phi AS ngay,
    fb.nhom_dv_sys,
    CASE UPPER(fb.chi_nhanh_inter)
        WHEN 'HCM'            THEN 'BỆNH VIỆN KANGNAM SÀI GÒN'
        WHEN 'HỒ CHÍ MINH'   THEN 'BỆNH VIỆN KANGNAM SÀI GÒN'
        WHEN 'HÀ NỘI'         THEN 'BỆNH VIỆN KANGNAM HÀ NỘI'
        WHEN 'BẮC NINH'       THEN 'VIỆN THẨM MỸ KANGNAM BẮC NINH'
        WHEN 'HẢI PHÒNG'      THEN 'VIỆN THẨM MỸ KANGNAM HẢI PHÒNG'
        WHEN 'BUÔN MÊ THUỘT'  THEN 'VIỆN THẨM MỸ KANGNAM BUÔN MA THUỘT'
        WHEN 'ĐÀ NẴNG'        THEN 'VIỆN THẨM MỸ KANGNAM ĐÀ NẴNG'
        WHEN 'CẦN THƠ'        THEN 'VIỆN THẨM MỸ KANGNAM CẦN THƠ'
        WHEN 'NGHỆ AN'        THEN 'VIỆN THẨM MỸ KANGNAM NGHỆ AN'
        WHEN 'THÁI NGUYÊN'    THEN 'VIỆN THẨM MỸ KANGNAM THÁI NGUYÊN'
        WHEN 'THANH HÓA'      THEN 'VIỆN THẨM MỸ KANGNAM THANH HÓA'
        WHEN 'BÌNH DƯƠNG'     THEN 'VIỆN THẨM MỸ KANGNAM BÌNH DƯƠNG'
        WHEN 'VINH'           THEN 'VIỆN THẨM MỸ KANGNAM VINH'
        ELSE fb.chi_nhanh_inter
    END                                                            AS chi_nhanh,
    CASE fb.vung
        WHEN 'Ho Chi Minh City' THEN 'SÀI GÒN'
        WHEN 'Hanoi'            THEN 'Hà Nội'
        WHEN 'Da Nang'          THEN 'Thành phố Đà Nẵng'
        WHEN 'Cần Thơ'          THEN 'Thành phố Cần Thơ'
        WHEN 'Haiphong'         THEN 'Thành phố Hải Phòng'
        ELSE CASE
            WHEN fb.chi_nhanh_inter ILIKE '%VIỆT KIỀU%' or fb.vk = 'VIỆT KIỀU' THEN fb.continent_vn
            WHEN fb.chi_nhanh_inter ILIKE '%QUỐC TẾ%' or fb.vk = 'QUỐC TẾ' THEN fb.continent_vn
            ELSE 'Tỉnh ' || regexp_replace(fb.vung, '\s*Province$', '')
        END
    END                                                            AS local_k,
    CASE WHEN fb.chi_nhanh_inter = 'VIỆT KIỀU' THEN fb.country_name_vn
         WHEN fb.chi_nhanh_inter = 'QUỐC TẾ'  THEN fb.country_name_vn
         ELSE 'Việt Nam'
    END                                                            AS quoc_gia,
    fb.chi_phi::text AS metric,
    fb.type_data,
    fb.page_id,
    fb.account_fb,
    fb.country_name_vn,fb.continent_vn,
    fb.actor_code,
    fb.nhom_dv_muc_tieu_code
FROM fb
),  __dbt__cte__stg_common_tongquan_khachhang as (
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
),  __dbt__cte__stg_frmack_crm_base as (
-- =============================================================================
-- stg_frmack_crm_base  (Pass 2.1 + 2.4)
-- =============================================================================
WITH x AS (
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
),  __dbt__cte__stg_frmack_cs_tickets as (
-- =============================================================================
-- stg_frmack_cs_tickets  (Pass 14)
-- Caresoft tickets: pick first service_id per ticket_id.
-- ROW_NUMBER ORDER BY ticket_id (matching original, not created_at).
-- Filter: Inbox Facebook + Inbox Facebook Out; updated_at >= 2025-01-01.
-- sdt/ad_id parsed from `requester`/`ad_id_value` JSON-like text columns,
-- used by stg_frmack_deal for the DealCS block.
-- nhom_dv_chinh_cs = `value` của phần tử có id = 9794 (label "Nhóm dịch vụ
-- chính") trong JSON array `custom_fields`, lấy qua LATERAL + LIMIT 1 để
-- không nhân dòng (custom_fields luôn là JSON array hợp lệ, không NULL/NaN).
-- Tạm comment (chưa dùng ở downstream) — xem README mục 12, knowledge.md.
-- =============================================================================
SELECT
    cta.ticket_id,
    cta.service_id,
    cta.created_at::date                                         AS ngay_tao,
    cta.requester_id,
    SUBSTRING(cta.requester FROM '"phone_no":\s*"([^"]+)"')      AS sdt,
    SUBSTRING(cta.ad_id_value FROM '\d+')                         AS ad_id,
    -- ndc.nhom_dv_chinh_cs,
    ROW_NUMBER() OVER (PARTITION BY cta.ticket_id ORDER BY cta.ticket_id) AS rnk
FROM "new_product"."public"."cs_ticket_api" cta
-- LEFT JOIN LATERAL (
--     SELECT elem ->> 'value' AS nhom_dv_chinh_cs
--     FROM jsonb_array_elements(cta.custom_fields::jsonb) AS elem
--     WHERE (elem ->> 'id')::int = 9794
--     LIMIT 1
-- ) ndc ON TRUE
WHERE cta.updated_at >= '2025-01-01 00:00:00'::timestamp without time zone
  AND cta.brand_id = 1
  AND cta.ticket_source IN ('Inbox Facebook', 'Inbox Facebook Out')
),  __dbt__cte__stg_frmack_cs_services as (
-- =============================================================================
-- stg_frmack_cs_services  (Pass 13)
-- Caresoft services: extract page_id and created_at from JSON detail.
-- =============================================================================
SELECT
    csa.service_id,
    csa.service_name,
    COALESCE(
        NULLIF(split_part(csa.detail, '"',   4), ''),
        NULLIF(split_part(csa.detail, '''', 4), '')
    )                                                               AS page_id,
    COALESCE(
        substring(csa.detail FROM '"created_at"\s*:\s*"([^"]+)"'),
        substring(csa.detail FROM '''created_at''\s*:\s*''([^'']+)''')
    )                                                               AS created_at
FROM "new_product"."public"."cs_services_api" csa
WHERE csa.detail IS NOT NULL
  AND csa.brand_id = 1
  AND csa.service_type = 'Inbox Facebook'
),  __dbt__cte__stg_frmack_doanh_so as (
-- =============================================================================
-- stg_frmack_doanh_so  (Pass 8)
-- Revenue data with chi_nhanh remap and local_k same formula as CRM.
-- =============================================================================
WITH a AS (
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
),  __dbt__cte__stg_frmack_inbox as (
-- =============================================================================
-- stg_frmack_inbox  (Pass 9)
-- Inbox Facebook with DISTINCT (matching original col list incl. id chiến dịch)
-- cn = split_part(1) for vk/chi_nhanh checks.
-- Regular LEFT JOIN campaign_name_split (not LATERAL LIMIT 1).
-- =============================================================================

WITH a AS (
    SELECT DISTINCT
        mik."tên chiến dịch",
        mik."vùng",
        mik."id chiến dịch"::text                                    AS id_chien_dich,
        mik."ngày"::date                                             AS ngay,
        mik."người liên hệ qua nhắn tin mới",
        lka.tinh,
        lka."chi nhánh"                                              AS chi_nhanh_qc,
        lka.ngay_hh,
        CASE
            WHEN split_part(mik."tên chiến dịch", '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde') THEN split_part(mik."tên chiến dịch", '_', 2)
        END                                                          AS page_code,
        CASE
            WHEN split_part(mik."tên chiến dịch", '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde') THEN split_part(mik."tên chiến dịch", '_', 8)
        END                                                          AS actor_code,
        CASE
            WHEN split_part(mik."tên chiến dịch", '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde') THEN split_part(mik."tên chiến dịch", '_', 5)
        END                                                          AS nhom_dv_muc_tieu_code,
        CASE
            WHEN split_part(mik."tên chiến dịch", '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde') THEN split_part(mik."tên chiến dịch", '_', 3)
            ELSE TRIM(split_part(mik."tên chiến dịch", '_', 1))
        END                                                          AS cn,
        CASE 
            WHEN split_part(mik."tên chiến dịch", '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde') THEN split_part(mik."tên chiến dịch", '_', 5)
            ELSE UPPER(TRIM(split_part(mik."tên chiến dịch", '_', 2)))
        END                                                          AS nhom_dv_qc,
        mik."vùng"                                                   AS local
    FROM "new_product"."public"."m_inbox_kangnam" mik
    LEFT JOIN LATERAL (
        SELECT lka1.tinh, lka1."chi nhánh", lka1.ngay_hh
        FROM "new_product"."public"."location_kangnam_adnet" lka1
        WHERE lka1.tinh = mik."vùng"
          AND mik."ngày"::date >= lka1.ngay_hh
        ORDER BY lka1.ngay_hh DESC LIMIT 1
    ) lka ON TRUE
    WHERE mik."ngày"::date >= '2025-08-01'::date
),
i AS (
    SELECT
        CASE WHEN a.cn ILIKE '%Hai Ngoai%' or a.cn = 'vki' THEN 'VIỆT KIỀU'
             WHEN a.cn ILIKE '%QUOC TE%' or a.cn = 'qte' THEN 'QUỐC TẾ'
             WHEN a.cn = 'exp' THEN 'exp'
             ELSE 'no'
        END                                                          AS vk,
        a.local,
        a."tên chiến dịch"                                           AS ten_ad,
        a.ngay,
        cns.nhom_dv                                                  AS nhom_dv_sys,
        CASE WHEN a.chi_nhanh_qc IS NULL AND a.cn NOT ILIKE '%QUOC TE%' THEN 'VIỆT KIỀU'
             WHEN a.chi_nhanh_qc IS NULL AND a.cn     ILIKE '%QUOC TE%' THEN 'QUỐC TẾ'
             ELSE a.chi_nhanh_qc
        END                                                          AS chi_nhanh_inter,
        a."người liên hệ qua nhắn tin mới"::text                    AS metric,
        upc.page_name  ,upc.page_id, a.actor_code, a.nhom_dv_muc_tieu_code, da.account_name AS account_fb
    FROM a
    -- Regular LEFT JOIN (not LATERAL) — matching original Pass 9
    LEFT JOIN "new_product"."public"."campaign_name_split" cns
           ON UPPER(cns.campain_name_split) = UPPER(a.nhom_dv_qc)
    LEFT JOIN "new_product"."public"."ucbt_page_config" upc
           ON upc.page_code = a.page_code
    -- Campaign không đi qua Caresoft ticket (Inbox không có ad_id_value); dùng
    -- "id chiến dịch" có sẵn trong m_inbox_kangnam để lấy account_fb (FB Ad Account name)
    LEFT JOIN "new_product"."public"."dim_campaign" dc
           ON dc.campaign_id::text = a.id_chien_dich
    LEFT JOIN "new_product"."public"."dim_account" da
           ON da.account_id::text = dc.ad_account_id::text
    WHERE a."người liên hệ qua nhắn tin mới" IS NOT NULL
)
SELECT
    i.vk,
    'DV'::text   AS ten_dv,
    'IB'::text   AS nguon,
    'IB'::text   AS nhom_nguon,
    'FB'::text   AS kenh,
    i.ngay,
    i.nhom_dv_sys AS nhom_dv,
    CASE i.chi_nhanh_inter
        WHEN 'HÀ NỘI' THEN 'BỆNH VIỆN KANGNAM HÀ NỘI'
        ELSE CASE UPPER(i.chi_nhanh_inter)
            WHEN 'HCM'            THEN 'BỆNH VIỆN KANGNAM SÀI GÒN'
            WHEN 'VK'             THEN 'VIỆT KIỀU'
            WHEN 'VIỆT KIỀU'     THEN 'VIỆT KIỀU'
            WHEN 'BẮC NINH'      THEN 'VIỆN THẨM MỸ KANGNAM BẮC NINH'
            WHEN 'HẢI PHÒNG'     THEN 'VIỆN THẨM MỸ KANGNAM HẢI PHÒNG'
            WHEN 'BUÔN MÊ THUỘT' THEN 'VIỆN THẨM MỸ KANGNAM BUÔN MA THUỘT'
            WHEN 'ĐÀ NẴNG'       THEN 'VIỆN THẨM MỸ KANGNAM ĐÀ NẴNG'
            WHEN 'CẦN THƠ'       THEN 'VIỆN THẨM MỸ KANGNAM CẦN THƠ'
            WHEN 'NGHỆ AN'       THEN 'VIỆN THẨM MỸ KANGNAM NGHỆ AN'
            WHEN 'THÁI NGUYÊN'   THEN 'VIỆN THẨM MỸ KANGNAM THÁI NGUYÊN'
            WHEN 'THANH HÓA'     THEN 'VIỆN THẨM MỸ KANGNAM THANH HÓA'
            WHEN 'BÌNH DƯƠNG'    THEN 'VIỆN THẨM MỸ KANGNAM BÌNH DƯƠNG'
            ELSE UPPER(i.chi_nhanh_inter)
        END
    END           AS chi_nhanh,
    CASE i.local
        WHEN 'Ho Chi Minh City' THEN 'SÀI GÒN'
        WHEN 'Hanoi'            THEN 'Hà Nội'
        WHEN 'Da Nang'          THEN 'Thành phố Đà Nẵng'
        WHEN 'Cần Thơ'          THEN 'Thành phố Cần Thơ'
        WHEN 'Haiphong'         THEN 'Thành phố Hải Phòng'
        ELSE CASE
            WHEN i.chi_nhanh_inter = 'VIỆT KIỀU' THEN 'VIỆT KIỀU'
            WHEN i.chi_nhanh_inter = 'QUỐC TẾ'  THEN 'QUỐC TẾ'
            ELSE 'Tỉnh ' || regexp_replace(i.local, '\s*Province$', '')
        END
    END           AS local_k,
    CASE WHEN i.chi_nhanh_inter = 'VIỆT KIỀU' THEN 'VIỆT KIỀU'
         WHEN i.chi_nhanh_inter = 'QUỐC TẾ'  THEN 'QUỐC TẾ'
         ELSE 'Việt Nam'
    END           AS quoc_gia,
    i.metric,
    'inbox'::text AS type_data,
    0             AS ticket_id,
    i.page_name,i.page_id,i.ten_ad as campaign,i.actor_code,i.account_fb,i.nhom_dv_muc_tieu_code
FROM i
),  __dbt__cte__stg_frmack_google as (
-- =============================================================================
-- stg_frmack_google  (Pass 10)
-- Google Ads: nhom_dv mapping (88888→VIỆT KIỀU, 99999/XLKH→THƯƠNG HIỆU)
-- chi_nhanh from campaign name segments.
-- =============================================================================
WITH base AS (
    SELECT
        cgk.campaign, cgk.account, cgk.cost, cgk.date::date          AS ngay,
        split_part(cgk.campaign, '_', 1)                              AS dv,
        split_part(cgk.campaign, '_', 2)                              AS cn1,
        split_part(cgk.campaign, '_', 3)                              AS cn2,
        split_part(cgk.campaign, ' - ', 1)                            AS cn_dash
    FROM "new_product"."public"."cp_google_kangnam" cgk
    WHERE cgk.account IS NOT NULL
      AND cgk.date::date >= '2025-08-01'::date
),
a AS (
    SELECT
        campaign, 'Web'::text AS channel, dv AS nhom_dv_raw, ngay,
        (cost::float8 * 23500)::text AS chi_phi, account,
        CASE WHEN cn1 IN ('VIỆT KIỀU','Viet')    THEN 'VIỆT KIỀU'
             WHEN campaign = 'XLKH'               THEN 'BỆNH VIỆN KANGNAM SÀI GÒN'
             WHEN cn1 = 'HN'                       THEN 'BỆNH VIỆN KANGNAM HÀ NỘI'
             WHEN cn1 = 'HCM'                      THEN 'BỆNH VIỆN KANGNAM SÀI GÒN'
             WHEN cn_dash = 'HCM'                  THEN 'BỆNH VIỆN KANGNAM SÀI GÒN'
             WHEN cn1||' '||cn2 = 'Can Tho'        THEN 'VIỆN THẨM MỸ KANGNAM CẦN THƠ'
             WHEN cn1||' '||cn2 = 'Da Nang'        THEN 'VIỆN THẨM MỸ KANGNAM ĐÀ NẴNG'
             WHEN cn1||' '||cn2 = 'Hai Phong'      THEN 'VIỆN THẨM MỸ KANGNAM HẢI PHÒNG'
             WHEN cn1||' '||cn2 = 'Nghe An'        THEN 'VIỆN THẨM MỸ KANGNAM NGHỆ AN'
             WHEN cn1||' '||cn2 = 'Quoc Te'        THEN 'QUỐC TẾ'
             ELSE NULL
        END AS chi_nhanh
    FROM base
)
SELECT
    a.campaign,
    CASE WHEN a.chi_nhanh ILIKE '%VIỆT KIỀU%' THEN 'VIỆT KIỀU'
         WHEN a.chi_nhanh ILIKE '%QUỐC TẾ%'  THEN 'QUỐC TẾ'
         ELSE 'no'
    END                                                              AS vk,
    'DV'::text                                                       AS ten_dv,
    'MD - Search'::text                                                       AS nguon,
    'MD - Search'::text                                                       AS nhom_nguon,
    a.channel                                                        AS kenh,
    a.ngay,
    CASE WHEN a.nhom_dv_raw = '88888'            THEN 'VIỆT KIỀU'
         WHEN a.nhom_dv_raw IN ('99999','XLKH')  THEN 'THƯƠNG HIỆU'
         ELSE pc.name
    END                                                              AS nhom_dv,
    a.chi_nhanh,
    CASE a.chi_nhanh
        WHEN 'BỆNH VIỆN KANGNAM SÀI GÒN'      THEN 'SÀI GÒN'
        WHEN 'BỆNH VIỆN KANGNAM HÀ NỘI'        THEN 'HÀ NỘI'
        WHEN 'VIỆN THẨM MỸ KANGNAM CẦN THƠ'   THEN 'Thành phố Cần Thơ'
        WHEN 'VIỆN THẨM MỸ KANGNAM ĐÀ NẴNG'   THEN 'Thành phố Đà Nẵng'
        WHEN 'VIỆN THẨM MỸ KANGNAM HẢI PHÒNG' THEN 'Thành phố Hải Phòng'
        WHEN 'VIỆN THẨM MỸ KANGNAM NGHỆ AN'    THEN 'Tỉnh Nghệ An'
        ELSE a.chi_nhanh
    END                                                              AS local_k,
    CASE WHEN a.chi_nhanh = 'VIỆT KIỀU' THEN 'VIỆT KIỀU'
         WHEN a.chi_nhanh = 'QUỐC TẾ'  THEN 'QUỐC TẾ'
         ELSE 'Việt Nam'
    END                                                              AS quoc_gia,
    a.chi_phi                                                        AS metric,
    CASE WHEN a.account <> 'Thương hiệu - Brand' THEN 'Google_cd'
         ELSE 'Google_th'
    END                                                              AS type_data,
    0                                                                AS ticket_id
FROM a
LEFT JOIN "new_product"."public"."product_category" pc
       ON pc.id::text = a.nhom_dv_raw AND pc.brand_etl = 1
),  __dbt__cte__stg_frmack_deal as (
-- =============================================================================
-- stg_frmack_deal
-- "DealCS" block: Caresoft tickets with FB ad attribution (ad_id parsed from
-- cs_ticket_api.ad_id_value via stg_frmack_cs_tickets), enriched the same way
-- as the CRM-based branches in int_frmack_union (campaign/page/actor/account_fb).
-- metric = phone number (sdt), parsed from cs_ticket_api.requester.phone_no.
-- Điều kiện: sdt NOT NULL, ad_id NOT NULL, ngay_tao >= start_date.
-- Lưu ý: local_k = 'KXĐ' vì ticket không có region (vùng) của ad impression.
-- page_name lấy qua page_code + ucbt_page_config (KHÔNG dùng cs_services —
-- xem README mục 5, cách đó đã bị revert vì gây page NULL sai).
-- =============================================================================

WITH base AS (
    SELECT
        t.ticket_id,
        t.ngay_tao,
        t.sdt,
        t.ad_id,
        dc.campaign_name,
        da.account_name                                              AS account_fb,
        CASE
            WHEN split_part(dc.campaign_name, '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde')
            THEN split_part(dc.campaign_name, '_', 2)
        END                                                          AS page_code,
        CASE
            WHEN split_part(dc.campaign_name, '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde')
            THEN split_part(dc.campaign_name, '_', 3)
        END                                                          AS cn,
        CASE
            WHEN split_part(dc.campaign_name, '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde')
            THEN split_part(dc.campaign_name, '_', 5)
        END                                                          AS nhom_dv_raw,
        CASE
            WHEN split_part(dc.campaign_name, '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde')
            THEN split_part(dc.campaign_name, '_', 8)
        END                                                          AS actor_code
    FROM __dbt__cte__stg_frmack_cs_tickets t
    LEFT JOIN "new_product"."public"."dim_camp_adset_ad" dcaa
           ON dcaa.ad_id::text = t.ad_id::text
    LEFT JOIN "new_product"."public"."dim_campaign" dc
           ON dc.campaign_id::text = dcaa.ad_campaign_id::text
    LEFT JOIN "new_product"."public"."dim_account" da
           ON da.account_id::text = dcaa.account_id::text
    WHERE t.rnk = 1
      AND t.sdt   IS NOT NULL
      AND t.ad_id IS NOT NULL
      AND t.ngay_tao >= '2025-08-01'::date
),
enriched AS (
    SELECT
        b.*,
        CASE
            WHEN b.cn ILIKE '%Hai Ngoai%' OR b.cn = 'vki'  THEN 'VIỆT KIỀU'
            WHEN b.cn ILIKE '%QUOC TE%'   OR b.cn = 'qte'  THEN 'QUỐC TẾ'
            WHEN b.cn IN ('exp', 'expat')                   THEN 'exp'
            ELSE 'no'
        END                                                          AS vk,
        -- Không có vùng (region) của ad impression cho ticket → chỉ suy ra VK/QT, còn lại KXĐ
        CASE
            WHEN b.cn ILIKE '%QUOC TE%'   OR b.cn = 'qte'  THEN 'QUỐC TẾ'
            WHEN b.cn ILIKE '%Hai Ngoai%' OR b.cn = 'vki'  THEN 'VIỆT KIỀU'
            ELSE NULL
        END                                                          AS chi_nhanh_inter,
        COALESCE(cns.nhom_dv, b.nhom_dv_raw)                        AS nhom_dv_sys
    FROM base b
    LEFT JOIN LATERAL (
        SELECT nhom_dv
        FROM "new_product"."public"."campaign_name_split"
        WHERE UPPER(campain_name_split) = UPPER(b.nhom_dv_raw)
        LIMIT 1
    ) cns ON TRUE
)
SELECT
    e.vk,
    'DV'::text                                                       AS ten_dv,
    'MD - Facebook'::text                                            AS nguon,
    'Facebook'::text                                                 AS nhom_nguon,
    'FB'::text                                                       AS kenh,
    e.ngay_tao                                                       AS ngay,
    e.nhom_dv_sys                                                    AS nhom_dv,
    CASE UPPER(e.chi_nhanh_inter)
        WHEN 'HCM'            THEN 'BỆNH VIỆN KANGNAM SÀI GÒN'
        WHEN 'HỒ CHÍ MINH'   THEN 'BỆNH VIỆN KANGNAM SÀI GÒN'
        WHEN 'HÀ NỘI'         THEN 'BỆNH VIỆN KANGNAM HÀ NỘI'
        WHEN 'BẮC NINH'       THEN 'VIỆN THẨM MỸ KANGNAM BẮC NINH'
        WHEN 'HẢI PHÒNG'      THEN 'VIỆN THẨM MỸ KANGNAM HẢI PHÒNG'
        WHEN 'BUÔN MÊ THUỘT'  THEN 'VIỆN THẨM MỸ KANGNAM BUÔN MA THUỘT'
        WHEN 'ĐÀ NẴNG'        THEN 'VIỆN THẨM MỸ KANGNAM ĐÀ NẴNG'
        WHEN 'CẦN THƠ'        THEN 'VIỆN THẨM MỸ KANGNAM CẦN THƠ'
        WHEN 'NGHỆ AN'        THEN 'VIỆN THẨM MỸ KANGNAM NGHỆ AN'
        WHEN 'THÁI NGUYÊN'    THEN 'VIỆN THẨM MỸ KANGNAM THÁI NGUYÊN'
        WHEN 'THANH HÓA'      THEN 'VIỆN THẨM MỸ KANGNAM THANH HÓA'
        WHEN 'BÌNH DƯƠNG'     THEN 'VIỆN THẨM MỸ KANGNAM BÌNH DƯƠNG'
        WHEN 'VINH'           THEN 'VIỆN THẨM MỸ KANGNAM VINH'
        ELSE COALESCE(e.chi_nhanh_inter, 'KXĐ')
    END                                                              AS chi_nhanh,
    'KXĐ'::text                                                       AS local_k,
    CASE
        WHEN e.chi_nhanh_inter = 'VIỆT KIỀU' THEN 'VIỆT KIỀU'
        WHEN e.chi_nhanh_inter = 'QUỐC TẾ'  THEN 'QUỐC TẾ'
        ELSE 'Việt Nam'
    END                                                              AS quoc_gia,
    e.sdt::text                                                      AS metric,
    'DealCS'::text                                                   AS type_data,
    e.ticket_id,
    coalesce(e.campaign_name,'KXĐ')::text                            AS campaign,
    coalesce(upc.page_name,'KXĐ')::text                              AS page_name,
    e.page_code::text                                                AS page_id_from_camp,
    e.actor_code::text                                               AS actor_code,
    e.account_fb::text                                               AS account_fb,
    e.nhom_dv_raw::text                                               AS nhom_dv_muc_tieu_code
FROM enriched e
LEFT JOIN "new_product"."public"."ucbt_page_config" upc ON upc.page_code = e.page_code
),  __dbt__cte__int_frmack_union as (
-- =============================================================================
-- int_frmack_union  (Pass 11)
-- Union all sources (DC, DS, Lead, Inbox, TC, GG, BK, HL, DealCS) in original order.
-- Directly pulls from stg units to match original Pass 11 structure.
-- =============================================================================

-- DC (Pass 3)

-- crm_base_with_page dùng MATERIALIZED (Postgres 12+): CTE này được UNION lại
-- 5 lần (DC/Lead/TC/BK/HL) ở dưới. Postgres 14 mặc định INLINE CTE thay vì
-- materialize, nên nếu không ép, toàn bộ join bên trong (dim_campaign/
-- dim_account/ucbt_page_config/campaign_name_split LATERAL/stg_frmack_cs_*)
-- bị tính lại từ đầu cho MỖI nhánh UNION — xác nhận qua EXPLAIN (không
-- ANALYZE, chỉ xem plan): "Subquery Scan on crm_base_with_page" xuất hiện
-- đúng 5 lần trước khi thêm MATERIALIZED. Xem README.md mục 17.
WITH crm_base_with_page as MATERIALIZED (
    SELECT
        cb.*,dc.campaign_name,
        CASE
            WHEN split_part(dc.campaign_name, '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde') THEN split_part(dc.campaign_name, '_', 2)
        END                                                          AS page_code,
        CASE
            WHEN split_part(dc.campaign_name, '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde') THEN split_part(dc.campaign_name, '_', 8)
        END                                                          AS actor_code,
        CASE
            WHEN split_part(dc.campaign_name, '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde') THEN split_part(dc.campaign_name, '_', 5)
        END                                                          AS nhom_dv_muc_tieu_code,
        da.account_name                                              AS account_fb,
        mms.service_name                                             AS page_name_ticket
    FROM __dbt__cte__stg_frmack_crm_base cb
    LEFT JOIN "new_product"."public"."dim_camp_adset_ad" dcaa ON dcaa.ad_id::text = cb.ad_id::text
    LEFT JOIN "new_product"."public"."dim_campaign" dc ON dc.campaign_id::text = dcaa.ad_campaign_id::text
    LEFT JOIN "new_product"."public"."dim_account" da ON da.account_id::text = dcaa.account_id::text
    LEFT JOIN (
        SELECT * FROM __dbt__cte__stg_frmack_cs_tickets WHERE rnk = 1
    ) tcp ON tcp.ticket_id::text = cb.ticket_id::text
    LEFT JOIN (
        SELECT *, ROW_NUMBER() OVER (PARTITION BY service_id ORDER BY created_at DESC) AS rn
        FROM __dbt__cte__stg_frmack_cs_services
    ) mms ON mms.service_id::text = tcp.service_id::text AND mms.rn = 1
), payment_with_page as (
    SELECT
        ds.*,dc.campaign_name,
        CASE
            WHEN split_part(dc.campaign_name, '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde') THEN split_part(dc.campaign_name, '_', 2)
        END                                                          AS page_code,
        CASE
            WHEN split_part(dc.campaign_name, '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde') THEN split_part(dc.campaign_name, '_', 8)
        END                                                          AS actor_code,
        CASE
            WHEN split_part(dc.campaign_name, '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde') THEN split_part(dc.campaign_name, '_', 5)
        END                                                          AS nhom_dv_muc_tieu_code,
        da.account_name                                              AS account_fb,
        mms.service_name                                             AS page_name_ticket
    FROM __dbt__cte__stg_frmack_doanh_so ds
    LEFT JOIN "new_product"."public"."dim_camp_adset_ad" dcaa ON dcaa.ad_id::text = ds.ad_id::text
    LEFT JOIN "new_product"."public"."dim_campaign" dc ON dc.campaign_id::text = dcaa.ad_campaign_id::text
    LEFT JOIN "new_product"."public"."dim_account" da ON da.account_id::text = dcaa.account_id::text
    LEFT JOIN (
        SELECT * FROM __dbt__cte__stg_frmack_cs_tickets WHERE rnk = 1
    ) tcp ON tcp.ticket_id::text = ds.ticket_id::text
    LEFT JOIN (
        SELECT *, ROW_NUMBER() OVER (PARTITION BY service_id ORDER BY created_at DESC) AS rn
        FROM __dbt__cte__stg_frmack_cs_services
    ) mms ON mms.service_id::text = tcp.service_id::text AND mms.rn = 1
    WHERE ds.ngay >= '2025-08-01'::date
)
SELECT
    vk, ten_dv, "Nguon" AS nguon, "Nhom_nguon" AS nhom_nguon, kenh,
    ngay_den_cua AS ngay, nhom_dv, chi_nhanh_new AS chi_nhanh,
    local_k, quoc_gia, sdt::text AS metric,
    'DC'::text AS type_data, ticket_id,
    coalesce(cbwp.campaign_name,'KXĐ')::text AS campaign,
    coalesce(cbwp.page_name_ticket, upc.page_name,'KXĐ')::text as page_name,
    cbwp.page_code::text as page_id_from_camp,
    cbwp.actor_code::text as actor_code,
    cbwp.account_fb::text as account_fb,
    cbwp.nhom_dv_muc_tieu_code::text as nhom_dv_muc_tieu_code,
    cbwp.nhom_dv_KH_quan_tam::text as nhom_dv_KH_quan_tam,
    cbwp.nhom_dv_KH_quan_tam_goc::text as nhom_dv_KH_quan_tam_goc,
    cbwp.nhom_dv_chinh_booking::text as nhom_dv_chinh_booking,
    cbwp.nguon_moi_v2::text as nguon_moi_v2,
    cbwp.nhom_nguon_moi_v2::text as nhom_nguon_moi_v2
FROM crm_base_with_page cbwp
  left join "new_product"."public"."ucbt_page_config" upc on cbwp.page_code = upc.page_code
WHERE ngay_den_cua >= '2025-08-01'::date
  AND nhom_dv <> 'SAN PHAM' AND loai_ban_ghi = 2
  and (reason_cancel_booking not in ('tao_booking_bh') or reason_cancel_booking is null)

UNION ALL
-- DS (Pass 8)
SELECT
    vk, ten_dv, nguon, nhom_nguon, kenh, ngay,
    nhom_dv, chi_nhanh, local_k, quoc_gia, metric,
    type_data, ticket_id,
    coalesce(pwp.campaign_name,'KXĐ')::text AS campaign,
    coalesce(pwp.page_name_ticket, upc.page_name,'KXĐ')::text as page_name,
    pwp.page_code::text as page_id_from_camp,
    pwp.actor_code::text as actor_code,
    pwp.account_fb::text as account_fb,
    pwp.nhom_dv_muc_tieu_code::text as nhom_dv_muc_tieu_code,
    pwp.nhom_dv_KH_quan_tam::text as nhom_dv_KH_quan_tam,
    pwp.nhom_dv_KH_quan_tam_goc::text as nhom_dv_KH_quan_tam_goc,
    pwp.nhom_dv_chinh_booking::text as nhom_dv_chinh_booking,
    pwp.nguon_moi_v2::text as nguon_moi_v2,
    pwp.nhom_nguon_moi_v2::text as nhom_nguon_moi_v2
FROM payment_with_page pwp
  left join "new_product"."public"."ucbt_page_config" upc on pwp.page_code = upc.page_code

UNION ALL
-- Lead (Pass 5)
SELECT
    vk, ten_dv, "Nguon", "Nhom_nguon", kenh,
    ngay_tao AS ngay, nhom_dv, chi_nhanh_new,
    local_k, quoc_gia, sdt::text,
    'Lead', ticket_id,
    coalesce(cbwp.campaign_name,'KXĐ')::text AS campaign,
    coalesce(cbwp.page_name_ticket, upc.page_name,'KXĐ')::text as page_name,
    cbwp.page_code::text as page_id_from_camp,
    cbwp.actor_code::text as actor_code,
    cbwp.account_fb::text as account_fb,
    cbwp.nhom_dv_muc_tieu_code::text as nhom_dv_muc_tieu_code,
    cbwp.nhom_dv_KH_quan_tam::text as nhom_dv_KH_quan_tam,
    cbwp.nhom_dv_KH_quan_tam_goc::text as nhom_dv_KH_quan_tam_goc,
    cbwp.nhom_dv_chinh_booking::text as nhom_dv_chinh_booking,
    cbwp.nguon_moi_v2::text as nguon_moi_v2,
    cbwp.nhom_nguon_moi_v2::text as nhom_nguon_moi_v2
FROM crm_base_with_page cbwp
  left join "new_product"."public"."ucbt_page_config" upc on cbwp.page_code = upc.page_code
WHERE ngay_tao >= '2025-08-01'::date
  AND nhom_dv <> 'SAN PHAM' AND loai_ban_ghi = 1

UNION ALL
-- Inbox (Pass 9)
-- Không có liên kết CRM để tra new_source_id, nhưng nhánh này là Inbox
-- Facebook (m_inbox_kangnam) -> mặc định cứng theo catalog utm_source thật
-- của Kangnam (id=751 'Facebook', category 'Online') thay vì NULL.
SELECT
    vk, ten_dv, nguon, nhom_nguon, kenh, ngay,
    nhom_dv, chi_nhanh, local_k, quoc_gia, metric,
    type_data, ticket_id, campaign, page_name,page_id::text as page_id_from_camp,
    actor_code::text as actor_code,
    account_fb::text as account_fb,
    nhom_dv_muc_tieu_code::text as nhom_dv_muc_tieu_code,
    null::text as nhom_dv_KH_quan_tam,
    null::text as nhom_dv_KH_quan_tam_goc,
    null::text as nhom_dv_chinh_booking,
    'Facebook'::text as nguon_moi_v2,
    'Online'::text as nhom_nguon_moi_v2
FROM __dbt__cte__stg_frmack_inbox

UNION ALL
-- TC (Pass 4)
SELECT
    vk, ten_dv, "Nguon", "Nhom_nguon", kenh,
    ngay_den_cua AS ngay, nhom_dv, chi_nhanh_new,
    local_k, quoc_gia, sdt::text,
    'TC', ticket_id,
    coalesce(cbwp.campaign_name,'KXĐ')::text AS campaign,
    coalesce(cbwp.page_name_ticket, upc.page_name,'KXĐ')::text as page_name,
    cbwp.page_code::text as page_id_from_camp,
    cbwp.actor_code::text as actor_code,
    cbwp.account_fb::text as account_fb,
    cbwp.nhom_dv_muc_tieu_code::text as nhom_dv_muc_tieu_code,
    cbwp.nhom_dv_KH_quan_tam::text as nhom_dv_KH_quan_tam,
    cbwp.nhom_dv_KH_quan_tam_goc::text as nhom_dv_KH_quan_tam_goc,
    cbwp.nhom_dv_chinh_booking::text as nhom_dv_chinh_booking,
    cbwp.nguon_moi_v2::text as nguon_moi_v2,
    cbwp.nhom_nguon_moi_v2::text as nhom_nguon_moi_v2
FROM crm_base_with_page cbwp
  left join "new_product"."public"."ucbt_page_config" upc on cbwp.page_code = upc.page_code
WHERE ngay_den_cua >= '2025-08-01'::date
  AND nhom_dv <> 'SAN PHAM' AND tong_tien > 0 AND loai_ban_ghi = 2
  and (reason_cancel_booking <> 'tao_booking_bh' or reason_cancel_booking is null)

UNION ALL
-- GG (Pass 10)
-- Không có liên kết CRM, nhưng nhánh này là chi phí quảng cáo Google
-- (cp_google_kangnam) -> mặc định cứng theo catalog utm_source thật của
-- Kangnam (id=755 'Google_Ads', category 'Online') thay vì NULL.
SELECT
    vk, ten_dv, nguon, nhom_nguon, kenh, ngay,
    nhom_dv, chi_nhanh, local_k, quoc_gia, metric,
    type_data, ticket_id, campaign, null as page_name,null as page_id_from_camp,
    null as actor_code,
    null as account_fb,
    null as nhom_dv_muc_tieu_code,
    null::text as nhom_dv_KH_quan_tam,
    null::text as nhom_dv_KH_quan_tam_goc,
    null::text as nhom_dv_chinh_booking,
    'Google_Ads'::text as nguon_moi_v2,
    'Online'::text as nhom_nguon_moi_v2
FROM __dbt__cte__stg_frmack_google

UNION ALL
-- BK (Pass 6)
SELECT
    vk, ten_dv, "Nguon", "Nhom_nguon", kenh,
    ngay_tao AS ngay, nhom_dv, chi_nhanh_new,
    local_k, quoc_gia, sdt::text,
    'BKHL', ticket_id,
    coalesce(cbwp.campaign_name,'KXĐ')::text AS campaign,
    coalesce(cbwp.page_name_ticket, upc.page_name,'KXĐ')::text as page_name,
    cbwp.page_code::text as page_id_from_camp,
    cbwp.actor_code::text as actor_code,
    cbwp.account_fb::text as account_fb,
    cbwp.nhom_dv_muc_tieu_code::text as nhom_dv_muc_tieu_code,
    cbwp.nhom_dv_KH_quan_tam::text as nhom_dv_KH_quan_tam,
    cbwp.nhom_dv_KH_quan_tam_goc::text as nhom_dv_KH_quan_tam_goc,
    cbwp.nhom_dv_chinh_booking::text as nhom_dv_chinh_booking,
    cbwp.nguon_moi_v2::text as nguon_moi_v2,
    cbwp.nhom_nguon_moi_v2::text as nhom_nguon_moi_v2
FROM crm_base_with_page cbwp
  left join "new_product"."public"."ucbt_page_config" upc on cbwp.page_code = upc.page_code
WHERE ngay_tao >= '2025-08-01'::date
  AND nhom_dv <> 'SAN PHAM' AND loai_ban_ghi = 2
  and (reason_cancel_booking <> 'tao_booking_bh' or reason_cancel_booking is null)

UNION ALL
-- HL (Pass 7)
SELECT
    vk, ten_dv, "Nguon", "Nhom_nguon", kenh,
    ngay_hl AS ngay, nhom_dv, chi_nhanh_new,
    local_k, quoc_gia, sdt::text,
    'HL', ticket_id,
    coalesce(cbwp.campaign_name,'KXĐ')::text AS campaign,
    coalesce(cbwp.page_name_ticket, upc.page_name,'KXĐ')::text as page_name,
    cbwp.page_code::text as page_id_from_camp,
    cbwp.actor_code::text as actor_code,
    cbwp.account_fb::text as account_fb,
    cbwp.nhom_dv_muc_tieu_code::text as nhom_dv_muc_tieu_code,
    cbwp.nhom_dv_KH_quan_tam::text as nhom_dv_KH_quan_tam,
    cbwp.nhom_dv_KH_quan_tam_goc::text as nhom_dv_KH_quan_tam_goc,
    cbwp.nhom_dv_chinh_booking::text as nhom_dv_chinh_booking,
    cbwp.nguon_moi_v2::text as nguon_moi_v2,
    cbwp.nhom_nguon_moi_v2::text as nhom_nguon_moi_v2
FROM crm_base_with_page cbwp
  left join "new_product"."public"."ucbt_page_config" upc on cbwp.page_code = upc.page_code
WHERE ngay_hl >= '2025-08-01'::date
  AND nhom_dv <> 'SAN PHAM' AND loai_ban_ghi = 2
  and (reason_cancel_booking <> 'tao_booking_bh' or reason_cancel_booking is null)

UNION ALL
-- DealCS (Caresoft ticket, ad-attributed, metric = số điện thoại)
-- Không có liên kết CRM, nhưng nhánh này chỉ lấy ticket có FB ad_id
-- (stg_frmack_deal: nguon = 'MD - Facebook', kenh = 'FB') -> mặc định cứng
-- theo catalog utm_source thật của Kangnam (id=751 'Facebook', category
-- 'Online') thay vì NULL. Khác với DealCS bên func_report_marketing_ad_cost_pr
-- (nguồn Google Search) — 2 pipeline lấy DealCS theo tiêu chí khác nhau.
SELECT
    vk, ten_dv, nguon, nhom_nguon, kenh, ngay,
    nhom_dv, chi_nhanh, local_k, quoc_gia, metric,
    type_data, ticket_id, campaign, page_name, page_id_from_camp,
    actor_code, account_fb, nhom_dv_muc_tieu_code,
    null::text as nhom_dv_KH_quan_tam,
    null::text as nhom_dv_KH_quan_tam_goc,
    null::text as nhom_dv_chinh_booking,
    'Facebook'::text as nguon_moi_v2,
    'Online'::text as nhom_nguon_moi_v2
FROM __dbt__cte__stg_frmack_deal
),  __dbt__cte__int_frmack_region as (
-- =============================================================================
-- int_frmack_region  (Pass 12)
-- Compute tinh_noi (normalize local_k) and region (from ggs_region_map).
-- =============================================================================
WITH re_map AS (
    SELECT *,
           CASE WHEN local_k ~~* '%thành phố%'
                    THEN regexp_replace(local_k, '^Thành phố\s*', '')::varchar
                WHEN local_k ~~* '%Tỉnh%'
                    THEN regexp_replace(local_k, '^Tỉnh\s*', '')::varchar
                WHEN local_k ~~ '%Bà Rịa%'
                    THEN 'Bà Rịa – Vũng Tàu'::varchar
                WHEN local_k ~~* '%VIỆT KIỀU%'
                    THEN 'VIỆT KIỀU'::varchar
                ELSE local_k::varchar
           END AS tinh_noi
    FROM __dbt__cte__int_frmack_union
)
SELECT
    r.*,
    CASE WHEN r.tinh_noi = 'Bà Rịa - Vũng Tàu'          THEN 'Hồ Chí Minh và lân cận'
         WHEN r.tinh_noi ILIKE '%Lào Cai%'              THEN 'Miền Bắc mở rộng'
         WHEN r.tinh_noi ILIKE '%Yên Bái%'              THEN 'Miền Bắc mở rộng'
         WHEN r.tinh_noi ILIKE '%Huế%'                  THEN 'Đà nẵng lân cận'
         WHEN r.tinh_noi = 'KXĐ' OR grm.region is null  THEN 'KXĐ'
         ELSE grm.region
    END AS region
FROM re_map r
LEFT JOIN "new_product"."public"."ggs_region_map" grm
       ON grm.location = r.tinh_noi::text
) -- =============================================================================
-- frmack_report_marketing_kn  (Pass 15 — Final output)
-- 3 streams exactly as in original:
--   Stream 1 (FB cost)     : t_fb_cost → map page by page_id
--   Stream 2 (non-FB, id≠0): t_mkt_cp  → map page by ticket_id (LEFT JOIN)
--   Stream 3 (non-FB, id=0): t_mkt_cp  → page = KXĐ
-- =============================================================================

-- ── Stream 1: Facebook cost ─────────────────────────────────────────────────
SELECT
    f.vk,
    f.ten_dv,
    f.nguon                                                  AS "Nguon",
    f.nhom_nguon                                             AS "Nhom_nguon",
    f.kenh,
    f.ngay                                                   AS "date",
    f.nhom_dv_sys                                            AS nhom_dv,
    f.chi_nhanh,
    f.local_k,
    f.quoc_gia,
    ccm.continent                                            AS chau_luc,
    f.metric                                                 AS "Metric",
    f.type_data,
    CASE WHEN mcp.page_name = 'N/A' THEN 'KXĐ' ELSE mcp.page_name END                                          AS page,
    f.page_id,
    CASE
        WHEN f.vk = 'VIỆT KIỀU'                         THEN UPPER(f.local_k)
        WHEN f.vk = 'QUỐC TẾ'                           THEN UPPER(f.local_k)
        WHEN tn.tinh_noi = 'Bà Rịa - Vũng Tàu'          THEN 'HỒ CHÍ MINH VÀ LÂN CẬN'
        WHEN tn.tinh_noi ILIKE '%Lào Cai%'              THEN 'MIỀN BẮC MỞ RỘNG'
        WHEN tn.tinh_noi ILIKE '%Yên Bái%'              THEN 'MIỀN BẮC MỞ RỘNG'
        WHEN tn.tinh_noi ILIKE '%Huế%'                  THEN 'ĐÀ NẴNG LÂN CẬN'
        WHEN tn.tinh_noi = 'KXĐ' or grm.region is null  THEN 'KXĐ'
        ELSE UPPER(grm.region)
    END                                                      AS region,
    tn.tinh_noi,
    f.camp_name                                              AS campaign,
    f.account_fb,
    COALESCE(f.actor_code,'KXĐ')::text                       AS actor,
    cns_mt.nhom_dv                                           AS nhom_dv_muc_tieu,
    null::text                                                AS nhom_dv_KH_quan_tam,
    null::text                                                AS nhom_dv_KH_quan_tam_goc,
    null::text                                                AS nhom_dv_chinh_booking,
    -- Không có liên kết CRM, nhưng Stream 1 chỉ là chi phí quảng cáo Facebook
    -- (int_frmack_fb_cost) -> mặc định cứng theo catalog utm_source thật của
    -- Kangnam (id=751 'Facebook', category 'Online') thay vì NULL.
    'Facebook'::text                                          AS nguon_moi_v2,
    'Online'::text                                            AS nhom_nguon_moi_v2
FROM __dbt__cte__int_frmack_fb_cost f
-- Compute tinh_noi inline (same re_map formula as Pass 12)
LEFT JOIN LATERAL (
    SELECT
        CASE WHEN f.local_k ~~* '%thành phố%'
                 THEN regexp_replace(f.local_k, '^Thành phố\s*', '')
             WHEN f.local_k ~~* '%Tỉnh%'
                 THEN regexp_replace(f.local_k, '^Tỉnh\s*', '')
             WHEN f.local_k ~~ '%Bà Rịa%'
                 THEN 'Bà Rịa – Vũng Tàu'
             WHEN f.local_k ~~* '%VIỆT KIỀU%'
                 THEN 'VIỆT KIỀU'
             ELSE f.local_k
        END AS tinh_noi
) tn ON TRUE
LEFT JOIN "new_product"."public"."ggs_region_map" grm
       ON grm.location = tn.tinh_noi
LEFT JOIN "new_product"."public"."dim_page" mcp ON mcp.page_id::text = f.page_id::text
LEFT JOIN "new_product"."public"."ucbt_country_continent" ccm
    ON ccm.country = f.quoc_gia
LEFT JOIN LATERAL (
    SELECT nhom_dv FROM "new_product"."public"."campaign_name_split"
    WHERE UPPER(campain_name_split) = UPPER(f.nhom_dv_muc_tieu_code) LIMIT 1
) cns_mt ON TRUE

UNION ALL

-- ── Stream 2: non-FB, ticket_id ≠ 0 → map page via ticket → service ────────
SELECT
    m.vk,
    m.ten_dv,
    m.nguon                                                  AS "Nguon",
    m.nhom_nguon                                             AS "Nhom_nguon",
    m.kenh,
    m.ngay                                                   AS "date",
    m.nhom_dv,
    m.chi_nhanh,
    m.local_k,
    m.quoc_gia,
    ccm.continent                                            AS chau_luc,
    m.metric                                                 AS "Metric",
    m.type_data,
    m.page_name                                         AS page,
    m.page_id_from_camp                                         AS page_id,
    CASE WHEN ccm.continent IS NULL THEN UPPER(m.region) ELSE UPPER(ccm.continent) END AS region,
    m.tinh_noi,
    m.campaign,
    m.account_fb                                             AS account_fb,
    COALESCE(m.actor_code,'KXĐ')::text                       AS actor,
    cns_mt.nhom_dv                                           AS nhom_dv_muc_tieu,
    COALESCE(m.nhom_dv_KH_quan_tam,'KXĐ')::text                AS nhom_dv_KH_quan_tam,
    COALESCE(m.nhom_dv_KH_quan_tam_goc,'KXĐ')::text            AS nhom_dv_KH_quan_tam_goc,
    m.nhom_dv_chinh_booking                                  AS nhom_dv_chinh_booking,
    m.nguon_moi_v2                                           AS nguon_moi_v2,
    m.nhom_nguon_moi_v2                                      AS nhom_nguon_moi_v2
FROM __dbt__cte__int_frmack_region m
    LEFT JOIN "new_product"."public"."ucbt_country_continent" ccm
        ON ccm.country = m.quoc_gia
    LEFT JOIN LATERAL (
        SELECT nhom_dv FROM "new_product"."public"."campaign_name_split"
        WHERE UPPER(campain_name_split) = UPPER(m.nhom_dv_muc_tieu_code) LIMIT 1
    ) cns_mt ON TRUE
WHERE m.ticket_id <> 0

UNION ALL

-- ── Stream 3: non-FB, ticket_id = 0 or NULL → page = KXĐ ───────────────────
SELECT
    m.vk,
    m.ten_dv,
    m.nguon                                                  AS "Nguon",
    m.nhom_nguon                                             AS "Nhom_nguon",
    m.kenh,
    m.ngay                                                   AS "date",
    m.nhom_dv,
    m.chi_nhanh,
    m.local_k,
    m.quoc_gia,
    ccm.continent                                            AS chau_luc,
    m.metric                                                 AS "Metric",
    m.type_data,
    COALESCE(m.page_name,'KXĐ')::text                        AS page,
    COALESCE(m.page_id_from_camp,'KXĐ')::text                  AS page_id,
    CASE WHEN ccm.continent IS NULL THEN UPPER(m.region) ELSE UPPER(ccm.continent) END AS region,
    m.tinh_noi,
    m.campaign,
    COALESCE(m.account_fb,'KXĐ')::text                       AS account_fb,
    COALESCE(m.actor_code,'KXĐ')::text                       AS actor,
    COALESCE(cns_mt.nhom_dv,'KXĐ')::text                      AS nhom_dv_muc_tieu,
    COALESCE(m.nhom_dv_KH_quan_tam,'KXĐ')::text                AS nhom_dv_KH_quan_tam,
    COALESCE(m.nhom_dv_KH_quan_tam_goc,'KXĐ')::text            AS nhom_dv_KH_quan_tam_goc,
    COALESCE(m.nhom_dv_chinh_booking,'KXĐ')::text             AS nhom_dv_chinh_booking,
    COALESCE(m.nguon_moi_v2,'KXĐ')::text                      AS nguon_moi_v2,
    COALESCE(m.nhom_nguon_moi_v2,'KXĐ')::text                 AS nhom_nguon_moi_v2
FROM __dbt__cte__int_frmack_region m
    LEFT JOIN "new_product"."public"."ucbt_country_continent" ccm
        ON ccm.country = m.quoc_gia
    LEFT JOIN LATERAL (
        SELECT nhom_dv FROM "new_product"."public"."campaign_name_split"
        WHERE UPPER(campain_name_split) = UPPER(m.nhom_dv_muc_tieu_code) LIMIT 1
    ) cns_mt ON TRUE
WHERE (m.ticket_id = 0 OR m.ticket_id IS NULL)