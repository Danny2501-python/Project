
-- =============================================================================
-- mart_report_marketing_ad_cost_pr  (Final output)
-- Ghi đè toàn bộ bảng report_marketing_ad_cost_pr_v2 mỗi lần chạy.
-- Đây là model table duy nhất trong pipeline Paris.
-- =============================================================================

-- paris_pages/paris_accounts_named: bản dedupe CHỈ trong phạm vi Paris
-- (brand_etl=3) của cs_facebook_insight, thay thế dim_page/dim_account (dùng
-- chung toàn tập đoàn, không lọc brand — xem gotcha giải thích ở dưới, ngay
-- trước 2 JOIN dùng các CTE này). Viết dạng CTE dedupe 1 lần (giống cách
-- paris_fb_accounts ở int_frmacpr_erp_conv.sql) thay vì LATERAL scan theo
-- từng dòng — LATERAL trực tiếp trên cs_facebook_insight (~500K dòng) cho
-- mỗi dòng trong ~512K dòng output sẽ quá chậm (đã thử, phải huỷ vì chạy quá
-- lâu); CTE dedupe trước rồi JOIN thường (hash join) nhanh hơn nhiều bậc.
WITH  __dbt__cte__stg_frmacpr_leads_lines as (
-- =============================================================================
-- stg_frmacpr_leads_lines
-- PASS 1 & 2: Lấy leads và lines của brand Paris (brand_etl = 3).
-- Materialized ephemeral – chỉ dùng nội bộ trong pipeline.
-- =============================================================================
-- Leads
WITH paris_leads AS (
    SELECT
        cl.id,
        cl.ticket_id,
        cl.overseas_vietnamese,
        cl.contact_name,
        cl.code_customer,
        cl.phone,
        cl.arrival_date,
        cl.create_date,
        cl.create_on,
        cl.booking_date,
        cl.name,
        cl.amount_paid,
        cl.type_crm_id,
        cl.type_data_partner,
        cl.type,
        cl.active,
        cl.brand_id,
        cl.company_id,
        cl.campaign_id,
        cl.stage_id,
        cl.department_id,
        cl.source_id,
        cl.new_source_id,
        cl.create_by,
        cl.create_by_department,
        cl.brand_etl,
        cl.state_id,
        cl.country_id
    FROM "new_product"."public"."crm_lead" cl
    WHERE cl.brand_etl = 3
      AND cl.create_by_department IS NOT NULL
),

-- Lines
paris_lines AS (
    SELECT
        id,
        crm_id,
        product_id,
        stage,
        create_date,
        brand_etl,
        total_received
    FROM "new_product"."public"."crm_line"
    WHERE brand_etl = 3
)

-- Expose leads joined with lines so downstream models can filter
SELECT
    l.id                        AS lead_id,
    l.ticket_id,
    l.overseas_vietnamese,
    l.phone,
    l.arrival_date,
    l.create_date,
    l.booking_date,
    l.type_crm_id,
    l.type,
    l.stage_id,
    l.source_id,
    l.new_source_id,
    l.company_id,
    l.brand_etl,
    l.state_id,
    l.country_id,
    ln.product_id,
    ln.total_received,
    ln.stage                    AS line_stage
FROM paris_leads l
LEFT JOIN paris_lines ln ON ln.crm_id = l.id
),  __dbt__cte__stg_dv_khach_hang_quan_tam_paris as (


-- Bản Paris (brand_etl = 3) của stg_dv_khach_hang_quan_tam.sql (bản gốc chỉ
-- tính brand_etl = 1 - Kangnam, theo đúng quy ước "mỗi brand 1 bản riêng
-- trong common/" đã áp dụng cho stg_booking_nhom_dich_vu_chinh.sql). Logic
-- giữ nguyên y hệt bản KN, chỉ đổi brand_etl + đổi source('crm_base', ...)
-- sang source('paris', ...) cho nhất quán với cách func_report_marketing_ad_cost_pr
-- khai báo nguồn (paris/sources.yml đã có sẵn crm_lead/crm_line/stag_sources/
-- view_stag_products — cùng bảng vật lý với source('crm_base', ...)).
--
-- Lấy nhóm dịch vụ khách hàng quan tâm ĐẦU TIÊN (crm_line sớm nhất của
-- customer đó, tie-break cline_id) — KHÔNG phải nhóm dịch vụ mới nhất.

WITH cline as (
    SELECT
        cl.id as crm_id,
        cl.code_customer,
        cln.brand_etl,
        cln.id as cline_id,
        cln.stage, ss.source as source, ss.category_source_code,
        CASE
            WHEN cl.customer_come = 'yes' then cl.arrival_date + interval '7 hours'
            else cl.booking_date + interval '7 hours'
        END as booking_report_date,
        cln.create_date + interval '7 hours' as cline_created_date,
        sp.product_group
    FROM "new_product"."public"."crm_line" cln
        left join "new_product"."public"."crm_lead" cl on cl.id = cln.crm_id and cl.brand_etl = cln.brand_etl
        left join "new_product"."public"."stag_sources" ss on ss.old_id = cl.source_id and ss.brand_id = cl.brand_etl
        left join "new_product"."public"."view_stag_products" sp on sp.product_id = cln.product_id and sp.brand_etl = cln.brand_etl
    WHERE cln.brand_etl = 3
), cline_rank as (
-- Cùng gotcha tie-break đã ghi ở bản KN (common/knowledge.md mục 3): nhiều
-- cline cùng booking có thể có cline_created_date giống hệt nhau (insert
-- cùng batch) -> thêm cline_id làm tiêu chí phụ.
SELECT cl.*, ROW_NUMBER() OVER (PARTITION BY cl.crm_id ORDER BY cl.cline_created_date, cl.cline_id) as cus_bk_line_order
FROM cline cl
)
SELECT
    cr.crm_id,
    cr.code_customer,
    cr.source, cr.category_source_code,
    cr.brand_etl,
    cr.booking_report_date,
    cr.product_group as first_product_group
from cline_rank cr
where cr.cus_bk_line_order = 1
),  __dbt__cte__stg_booking_nhom_dich_vu_chinh_paris as (


-- Bản Paris (brand_etl = 3) của stg_booking_nhom_dich_vu_chinh.sql (bản gốc
-- chỉ tính brand_etl = 1 - Kangnam, tự document rõ "theo đúng quy ước chung
-- của các model trong common/ - chỉ tính Kangnam"). Logic giữ nguyên y hệt
-- bản KN: cline có cln.id NHỎ NHẤT trong booking, nhom_dich_vu_chinh =
-- view_stag_products.product_group (nhãn đã bake sẵn, dùng chung toàn hệ
-- thống). Đổi source('crm_base', ...) sang source('paris', ...) cho nhất
-- quán với cách func_report_marketing_ad_cost_pr khai báo nguồn.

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
WHERE cln.brand_etl = 3
ORDER BY cl.id, cln.id
),  __dbt__cte__stg_frmacpr_deal_cs as (
-- =============================================================================
-- stg_frmacpr_deal_cs
-- PASS x: Số deal nguồn google ads.
-- =============================================================================
WITH ticket_cs_gg AS (
SELECT 
    'MD - GoogleAds'                                                            AS nguon,
    'MD'                                                                        AS nhom_nguon,
    'Google'                                                                    AS kenh,
    cta.created_at::date                                                        AS ngay,
    COALESCE(SPLIT_PART(ggcal.campaign_name, '_', 2),ctsda.utm_campaign)        AS nhom_dv,
    COALESCE(SPLIT_PART(ggcal.campaign_name, '_', 1),ctsda.utm_content)         AS chi_nhanh,
    COALESCE(SPLIT_PART(ggcal.campaign_name, '_', 3),ctsda.utm_content)         AS extra_info,
    COALESCE(ggcal.campaign_name, ctsda.utm_campaign)                           AS campaign_raw,
    substring(cta.requester FROM '"phone_no":\s*"(\d+)"')                       AS metric,
    'Deal_cs'                                                                   AS type_data
FROM "new_product"."public"."cs_ticket_api"                          cta
LEFT JOIN "new_product"."public"."cs_ticket_source_api"              ctsa
       ON cta.ticket_id = ctsa.ticket_id
LEFT JOIN "new_product"."public"."cs_ticket_source_detail_api"       ctsda
       ON ctsa.ticket_source_detail_id = ctsda.id  
LEFT JOIN "new_product"."public"."ggs_google_campaign_ads_list"      ggcal
        ON ctsda.utm_campaign = ggcal.campaign_id::text 
WHERE ctsda.utm_source ilike '%Google_Search%' 
        AND cta.created_at >= '2025-08-01' 
        AND cta.brand_id = 3
)
SELECT tcg.nguon, tcg.nhom_nguon,tcg.kenh,tcg.ngay,
     CASE
        WHEN UPPER(tcg.nhom_dv) LIKE '%KHAY TRONG%'
          OR (UPPER(tcg.nhom_dv) LIKE '%NIỀNG RĂNG%' AND extra_info LIKE '%TRONG SUỐT%')
          OR UPPER(tcg.nhom_dv) LIKE '%NIỀNG TRONG SUỐT%'                                               THEN 'Niềng răng khay trong'
        WHEN UPPER(tcg.nhom_dv) LIKE '%NIỀNG RĂNG%'
          OR UPPER(tcg.nhom_dv) LIKE '%NIENGRANG%'                                                      THEN 'Niềng răng mắc cài'
        WHEN UPPER(tcg.nhom_dv) = 'IMPLANT'
          OR UPPER(tcg.nhom_dv) = '20/6'                                                                THEN 'Implant'
        WHEN UPPER(tcg.nhom_dv) IN ('THƯƠNG HIỆU','THƯƠNG HIÊU','THUONGHIEU')                           THEN 'THUONG HIEU'
        WHEN UPPER(tcg.nhom_dv) LIKE '%RĂNG SỨ%' OR UPPER(tcg.nhom_dv) = 'BOCRANGSU'                    THEN 'Răng sứ'
        WHEN UPPER(tcg.nhom_dv) LIKE 'PHẪU THUẬT HÀM MẶT' OR UPPER(tcg.nhom_dv) = 'PHAUTHUATHAM'        THEN 'PTHM'
        ELSE UPPER(tcg.nhom_dv)
    END                                                             AS nhom_dv,
    CASE 
        WHEN UPPER(tcg.chi_nhanh) IN ('BD','BÌNH DƯƠNG')        THEN 'BÌNH DƯƠNG'
        WHEN UPPER(tcg.chi_nhanh) IN ('NA','NGHỆ AN')           THEN 'NGHỆ AN'
        WHEN UPPER(tcg.chi_nhanh) IN ('QN','QUẢNG NINH')        THEN 'QUẢNG NINH'
        WHEN UPPER(tcg.chi_nhanh) IN ('BV','HỒ CHÍ MINH')       THEN 'HỒ CHÍ MINH'
        WHEN UPPER(tcg.chi_nhanh) IN ('HN','HÀ NỘI')            THEN 'HÀ NỘI'
        WHEN UPPER(tcg.chi_nhanh) IN ('HP','QUẢNG NINH')        THEN 'QUẢNG NINH'
        WHEN UPPER(tcg.chi_nhanh) IN ('TH','THANH HÓA')         THEN 'THANH HÓA'
        WHEN UPPER(tcg.chi_nhanh) IN ('TN','THÁI NGUYÊN')       THEN 'THÁI NGUYÊN'
        WHEN UPPER(tcg.chi_nhanh) = 'VINH'                      THEN 'VINH'
        WHEN UPPER(tcg.chi_nhanh) IN ('ĐN','DN','ĐÀ NẴNG')      THEN 'ĐÀ NẴNG'
        WHEN UPPER(tcg.chi_nhanh) IN ('BMT','BUÔN MÊ THUỘT')    THEN 'BUÔN MÊ THUỘT'
        WHEN UPPER(tcg.chi_nhanh) IN ('BN','BẮC NINH')          THEN 'BẮC NINH'
        WHEN UPPER(tcg.chi_nhanh) IN ('NTH','CH','HỒ CHÍ MINH','HCM') THEN 'HỒ CHÍ MINH'
        WHEN UPPER(tcg.chi_nhanh) IN ('BT','TT','HÀ NỘI')       THEN 'HÀ NỘI'
        WHEN tcg.chi_nhanh IS NULL then 'KHÔNG XÁC ĐỊNH'
        ELSE chi_nhanh
    END                                                             AS chi_nhanh,
    tcg.metric,
    tcg.type_data,
    COALESCE(tcg.campaign_raw, 'KXĐ')::text                             AS campaign,
    -- actor: nhánh Deal_cs Paris lấy theo tiêu chí Google Search
    -- (ctsda.utm_source ilike '%Google_Search%'), không phải campaign FB
    -- theo convention 9-token -> luôn NULL, giống nhánh GG (Google) của model
    -- này và cách func_report_marketing_ad_cost_kn xử lý Google.
    NULL::text                                                          AS actor_code,
    -- nhom_dv_muc_tieu_code: cùng lý do actor_code, luôn NULL.
    NULL::text                                                          AS nhom_dv_muc_tieu_code,
    -- vk/ten_dv/local_k_raw/quoc_gia/page_id_raw/account_id_raw: thêm
    -- 2026-09-11 — nhánh Deal_cs không có liên kết CRM lẫn khái niệm FB
    -- Page/Account -> luôn NULL.
    NULL::text                                                          AS vk,
    NULL::text                                                          AS ten_dv,
    NULL::text                                                          AS local_k_raw,
    NULL::text                                                          AS quoc_gia,
    NULL::text                                                          AS page_id_raw,
    NULL::text                                                          AS account_id_raw,
    NULL::text                                                          AS page_code_raw,
    NULL::text                                                          AS nhom_dv_kh_quan_tam,
    NULL::text                                                          AS nhom_dv_chinh_booking
FROM ticket_cs_gg tcg
WHERE tcg.metric IS NOT NULL
),  __dbt__cte__int_frmacpr_erp_conv as (
-- =============================================================================
-- int_frmacpr_erp_conv
-- PASS 9–13: Lead, BK, BKHL, DC, TC từ dữ liệu CRM Paris.
-- Sử dụng lại stg_frmacpr_leads_lines làm base, join thêm metadata.
-- =============================================================================
-- Danh sách ad_account_id THẬT của Paris (lấy động từ cs_facebook_insight
-- brand_etl=3, không hard-code) — dùng để chặn rủi ro lẫn dữ liệu Kangnam khi
-- join dim_camp_adset_ad/dim_campaign (2 bảng build từ cs_facebook_insight
-- KHÔNG lọc brand, xem comment ở CTE base bên dưới).
WITH paris_fb_accounts AS (
    SELECT DISTINCT ad_account_id
    FROM "new_product"."public"."cs_facebook_insight"
    WHERE brand_etl = 3
),
base AS (
    SELECT
        CASE
            WHEN (ss2.org_source ilike '%display%' OR ss2.org_source ilike '%search%') AND ctsda.utm_source ilike '%Google_Search%' THEN 'MD - GoogleAds'
            ELSE ss2.org_source
        END                                                         AS nguon,
        ss2.org_category_code                                       AS nhom_nguon,
        CASE
            WHEN ss2.org_source LIKE '%Facebook%' THEN 'FB'
            WHEN ss2.org_source LIKE '%Seo%'      THEN 'Web'
            WHEN (ss2.org_source ilike '%display%' OR ss2.org_source ilike '%search%') AND ctsda.utm_source ilike '%Google_Search%' THEN 'Google'
            WHEN ss2.org_source LIKE '%Hotline%'  THEN 'Web'
            WHEN ss2.org_source LIKE '%Tiktok%'   THEN 'TikTok'
            ELSE 'Khác'
        END                                                         AS kenh,
        ll.lead_id,
        ll.arrival_date,
        ll.create_date,
        ll.booking_date,
        ll.overseas_vietnamese,
        ll.company_id,
        ll.phone,
        ll.type_crm_id,
        ll.type,
        ll.product_id,
        ll.total_received,
        ll.stage_id,
        ll.brand_etl,
        TRIM(mndap.nhom_dv_cpo)                                    AS nhom_dv,
        CASE
            WHEN ll.overseas_vietnamese = 'marketing' THEN 'Việt Kiều '
            ELSE mrc.name
        END                                                         AS chi_nhanh,
        ecs.name                                                    AS stage_name,
        substring(cta.requester FROM '"phone_no":\s*"(\d+)"') AS phone_no_ticket,
        COALESCE(us.name, monm.new_source_name)                     AS nguon_moi_v2,
        cat.name                                                    AS nhom_nguon_moi_v2,
        -- Chỉ nhận campaign_name khi account_id resolve được thực sự là 1
        -- trong các tài khoản FB của Paris (pfa.ad_account_id IS NOT NULL) —
        -- xem giải thích gotcha "lẫn ad_id giữa brand" ở comment CTE base.
        COALESCE(CASE WHEN pfa.ad_account_id IS NOT NULL THEN dcam.campaign_name END, 'KXĐ')::text AS campaign,
        CASE
            WHEN pfa.ad_account_id IS NOT NULL
             AND SPLIT_PART(dcam.campaign_name, '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde')
                THEN SPLIT_PART(dcam.campaign_name, '_', 8)
        END::text                                                   AS actor_code,
        -- nhom_dv_muc_tieu_code: thêm 2026-09-11, cùng cơ chế nhom_dv_muc_tieu
        -- đã dùng ở func_report_marketing_ad_cost_kn (README.md mục 10) —
        -- token vị trí 5 của campaign_name vừa join, cùng guard pfa/whitelist
        -- với actor_code. Tra ra tên chuẩn qua campaign_name_split ở mart.
        CASE
            WHEN pfa.ad_account_id IS NOT NULL
             AND SPLIT_PART(dcam.campaign_name, '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde')
                THEN SPLIT_PART(dcam.campaign_name, '_', 5)
        END::text                                                   AS nhom_dv_muc_tieu_code,
        -- page_code_raw: thêm 2026-09-11, cùng cơ chế page/page_id đã dùng ở
        -- func_report_marketing_ad_cost_kn (README.md mục 5/7) — token vị trí
        -- 2 của campaign_name vừa join, cùng guard pfa/whitelist. Tra tên qua
        -- ucbt_page_config ở mart (bỏ qua bước ưu tiên "page theo ticket/
        -- service" mà KN có — đơn giản hoá có chủ đích, xem LOGIC.md).
        CASE
            WHEN pfa.ad_account_id IS NOT NULL
             AND SPLIT_PART(dcam.campaign_name, '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde')
                THEN SPLIT_PART(dcam.campaign_name, '_', 2)
        END::text                                                   AS page_code_raw,
        -- account_id_raw: account đã verify thuộc Paris (dcaa.account_id, qua
        -- pfa) — tra tên tài khoản qua dim_account ở mart.
        CASE WHEN pfa.ad_account_id IS NOT NULL THEN dcaa.account_id END::text AS account_id_raw,
        -- vk: cờ Việt Kiều đơn giản — dữ liệu overseas_vietnamese của Paris
        -- CHỈ có giá trị 'marketing' cho Việt Kiều (verify 2026-09-11, không có
        -- 'expat'/'mkt_oversea' như bên KN) nên không tách được 'QUỐC TẾ'/'exp'
        -- riêng như KN.
        CASE WHEN ll.overseas_vietnamese = 'marketing' THEN 'VIỆT KIỀU' ELSE 'no' END AS vk,
        -- ten_dv: tên dịch vụ/sản phẩm cụ thể (sp đã join sẵn cho nhom_dv).
        sp.product                                                  AS ten_dv,
        -- local_k_raw/quoc_gia: cùng cơ chế res_country_state/res_country đã
        -- dùng ở KN (stg_frmack_crm_base.sql), qua ll.state_id/country_id.
        CASE
            WHEN rcs.name = 'Thành phố Hồ Chí Minh' THEN 'SÀI GÒN'
            WHEN rcs.name = 'Thành phố Hà Nội'       THEN 'Hà Nội'
            WHEN rcs.name IS NULL                      THEN 'KXĐ'
            WHEN rcs.code NOT LIKE '%VN-%'             THEN 'VIỆT KIỀU'
            ELSE rcs.name
        END                                                          AS local_k_raw,
        rc.name                                                      AS quoc_gia,
        -- nhom_dv_kh_quan_tam/nhom_dv_chinh_booking: bản Paris của 2 model
        -- dùng chung ở common/ (xem stg_dv_khach_hang_quan_tam_paris.sql,
        -- stg_booking_nhom_dich_vu_chinh_paris.sql).
        dkq.first_product_group                                     AS nhom_dv_kh_quan_tam,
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
        END                                                          AS nhom_dv_chinh_booking
    FROM __dbt__cte__stg_frmacpr_leads_lines               ll
    LEFT JOIN "new_product"."public"."cs_ticket_api"                cta
        ON cta.ticket_id = ll.ticket_id AND cta.brand_id = ll.brand_etl
    LEFT JOIN "new_product"."public"."cs_ticket_source_api"         ctsa
        ON cta.ticket_id = ctsa.ticket_id
    LEFT JOIN "new_product"."public"."cs_ticket_source_detail_api"  ctsda
        ON ctsa.ticket_source_detail_id = ctsda.id
    -- campaign/actor: dim_camp_adset_ad/dim_campaign (models/master_data) build
    -- từ source('public','cs_facebook_insight') KHÔNG lọc brand -> đã bao gồm
    -- sẵn dữ liệu Paris, dùng chung được với func_report_marketing_ad_cost_kn.
    -- Coverage đo thực tế (2026-09-10, Lead/BK/BKHL/DC/TC Paris từ 2025-08-01):
    -- chỉ ~13,5% (11.529/85.153) lead khớp được ad_id -> campaign_name, và một
    -- phần trong số đó vẫn theo campaign convention CŨ (token 1 không thuộc
    -- whitelist all_brand_mkt_camp) nên actor còn thấp hơn. Xem LOGIC.md.
    --
    -- GOTCHA đã verify 2026-09-10: ad_id Facebook KHÔNG đảm bảo tách biệt theo
    -- brand_etl trong cs_facebook_insight — cùng 1 ad_id (thậm chí cùng
    -- ad_campaign_id) có thể xuất hiện đồng thời ở brand_etl=1 (Kangnam) VÀ
    -- brand_etl=3 (Paris). dim_camp_adset_ad dedupe bằng ROW_NUMBER ORDER BY
    -- date DESC (không phân biệt brand) nên có thể trả về account_id của
    -- Kangnam cho 1 ad_id Paris nếu bản ghi Kangnam mới hơn. Join thêm
    -- paris_fb_accounts để CHỈ chấp nhận kết quả khi account_id resolve được
    -- thực sự thuộc Paris — xem CASE WHEN pfa.ad_account_id IS NOT NULL ở
    -- campaign/actor_code phía trên.
    LEFT JOIN "new_product"."public"."dim_camp_adset_ad"                        dcaa
           ON dcaa.ad_id::text = SUBSTRING(cta.ad_id_value FROM '\d+')
    LEFT JOIN paris_fb_accounts pfa ON pfa.ad_account_id = dcaa.account_id
    -- dim_campaign dedupe RIÊNG theo ad_campaign_id (không theo account) nên nếu
    -- campaign_id bị trùng chéo brand, dòng "thắng" ORDER BY date DESC có thể
    -- thuộc brand khác dù dcaa/pfa đã xác nhận đúng account Paris. Thêm điều
    -- kiện dcam.ad_account_id = dcaa.account_id để chỉ nhận campaign_name khi
    -- CÙNG account đã verify, chặn tận gốc thay vì chỉ lọc qua pfa phía sau.
    LEFT JOIN "new_product"."public"."dim_campaign"                             dcam
           ON dcam.campaign_id::text = dcaa.ad_campaign_id::text
          AND dcam.ad_account_id = dcaa.account_id
    LEFT JOIN "new_product"."public"."crm_stage"            ecs
           ON ecs.id = ll.stage_id AND ecs.brand_etl = 3
    LEFT JOIN "new_product"."public"."stag_sources"         ss1
           ON ss1.old_id = ll.source_id
    LEFT JOIN "new_product"."public"."stag_sources"         ss2
           ON ss2.old_id = ss1.id_pr
    LEFT JOIN "new_product"."public"."view_stag_products"   sp
           ON sp.product_id = ll.product_id AND sp.brand_etl = ll.brand_etl
    LEFT JOIN "new_product"."public"."m_nhom_dv_adnet_paris" mndap
           ON mndap.default_code = sp.default_code AND sp.brand_etl = 3
    LEFT JOIN "new_product"."public"."m_res_company"        mrc
           ON mrc.id = ll.company_id AND mrc.brand_etl = ll.brand_etl
    LEFT JOIN "new_product"."public"."utm_source"           us
           ON us.id = ll.new_source_id AND us.brand_id = ll.brand_etl
    -- Fallback khi crm_lead.new_source_id NULL: suy ra nguồn mới từ nguồn cũ
    -- (ll.source_id) qua bảng mapping master_data.m_utm_source_old_new_map.
    -- LATERAL + ORDER BY new_source_id LIMIT 1 để tránh fan-out (1 số
    -- old_source_id map sang >1 new_source_id — xem LOGIC.md).
    LEFT JOIN LATERAL (
        SELECT new_source_name, new_source_category_id
        FROM "new_product"."public"."m_utm_source_old_new_map" m
        WHERE m.old_source_id = ll.source_id AND m.brand_etl = ll.brand_etl
          AND ll.new_source_id IS NULL
        ORDER BY m.new_source_id
        LIMIT 1
    ) monm ON TRUE
    LEFT JOIN "new_product"."public"."crm_category_source"  cat
           ON cat.id = COALESCE(us.category_id, monm.new_source_category_id) AND cat.brand_etl = ll.brand_etl
    LEFT JOIN "new_product"."public"."res_country_state"    rcs
           ON rcs.id = ll.state_id AND rcs.brand_etl = 3
    LEFT JOIN "new_product"."public"."res_country"          rc
           ON rc.id = ll.country_id AND rc.brand_etl = 3
    LEFT JOIN __dbt__cte__stg_dv_khach_hang_quan_tam_paris dkq
           ON dkq.crm_id = ll.lead_id AND dkq.brand_etl = ll.brand_etl
    LEFT JOIN __dbt__cte__stg_booking_nhom_dich_vu_chinh_paris sbn
           ON sbn.crm_id = ll.lead_id AND sbn.brand_etl = ll.brand_etl
)

-- Lead (Pass 9)
SELECT nguon, nhom_nguon, kenh,
    create_date::date   AS ngay,
    nhom_dv, chi_nhanh,
    phone::text         AS metric,
    'Lead'::text        AS type_data,
    nguon_moi_v2, nhom_nguon_moi_v2,
    campaign, actor_code, nhom_dv_muc_tieu_code,
    page_code_raw, NULL::text AS page_id_raw, account_id_raw, vk, ten_dv,
    local_k_raw, quoc_gia, nhom_dv_kh_quan_tam, nhom_dv_chinh_booking
FROM base
WHERE create_date::date >= '2025-08-01'::date
  AND type = 'lead'
  AND stage_name IN ('Tiềm năng', 'Tham khảo', 'Đặt lịch')

-- Deal Caresoft nguồn google ads
UNION ALL
SELECT
    sfdc.nguon, sfdc.nhom_nguon,    sfdc.kenh,
    sfdc.ngay,  sfdc.nhom_dv,       sfdc.chi_nhanh,
    sfdc.metric,sfdc.type_data,
    -- Không có liên kết CRM để tra new_source_id, nhưng nhánh này CHỈ lấy
    -- Deal Caresoft nguồn Google Search (xem WHERE ctsda.utm_source ilike
    -- '%Google_Search%' trong stg_frmacpr_deal_cs) -> mặc định cứng theo
    -- catalog utm_source thật của Paris (id=735 'Google_Ads', category
    -- 'Online') thay vì để NULL.
    'Google_Ads'::text AS nguon_moi_v2, 'Online'::text AS nhom_nguon_moi_v2,
    sfdc.campaign, sfdc.actor_code, sfdc.nhom_dv_muc_tieu_code,
    -- page_code_raw/account_id_raw/vk/ten_dv/local_k_raw/quoc_gia/
    -- nhom_dv_kh_quan_tam/nhom_dv_chinh_booking: Deal_cs không có liên kết
    -- CRM/FB account (lấy theo tiêu chí Google Search) -> luôn NULL, cùng lý
    -- do campaign/actor_code NULL ở stg_frmacpr_deal_cs.sql.
    NULL::text AS page_code_raw, NULL::text AS page_id_raw, NULL::text AS account_id_raw,
    NULL::text AS vk, NULL::text AS ten_dv,
    NULL::text AS local_k_raw, NULL::text AS quoc_gia,
    NULL::text AS nhom_dv_kh_quan_tam, NULL::text AS nhom_dv_chinh_booking
FROM __dbt__cte__stg_frmacpr_deal_cs sfdc

UNION ALL
-- BK (Pass 10)
SELECT nguon, nhom_nguon, kenh,
    create_date::date   AS ngay,
    nhom_dv, chi_nhanh,
    phone::text         AS metric,
    'BK'::text          AS type_data,
    nguon_moi_v2, nhom_nguon_moi_v2,
    campaign, actor_code, nhom_dv_muc_tieu_code,
    page_code_raw, NULL::text AS page_id_raw, account_id_raw, vk, ten_dv,
    local_k_raw, quoc_gia, nhom_dv_kh_quan_tam, nhom_dv_chinh_booking
FROM base
WHERE create_date::date >= '2025-08-01'::date
  AND type_crm_id = 2

UNION ALL

-- BKHL – Hẹn lịch (Pass 11)
SELECT nguon, nhom_nguon, kenh,
    booking_date::date  AS ngay,
    nhom_dv, chi_nhanh,
    phone::text         AS metric,
    'BKHL'::text        AS type_data,
    nguon_moi_v2, nhom_nguon_moi_v2,
    campaign, actor_code, nhom_dv_muc_tieu_code,
    page_code_raw, NULL::text AS page_id_raw, account_id_raw, vk, ten_dv,
    local_k_raw, quoc_gia, nhom_dv_kh_quan_tam, nhom_dv_chinh_booking
FROM base
WHERE booking_date::date >= '2025-08-01'::date
  AND type_crm_id = 2

UNION ALL

-- DC – Đến cửa (Pass 12)
SELECT nguon, nhom_nguon, kenh,
    arrival_date::date  AS ngay,
    nhom_dv, chi_nhanh,
    phone::text         AS metric,
    'DC'::text          AS type_data,
    nguon_moi_v2, nhom_nguon_moi_v2,
    campaign, actor_code, nhom_dv_muc_tieu_code,
    page_code_raw, NULL::text AS page_id_raw, account_id_raw, vk, ten_dv,
    local_k_raw, quoc_gia, nhom_dv_kh_quan_tam, nhom_dv_chinh_booking
FROM base
WHERE arrival_date::date >= '2025-08-01'::date

UNION ALL

-- TC – Thành công (Pass 13)
SELECT nguon, nhom_nguon, kenh,
    arrival_date::date  AS ngay,
    nhom_dv, chi_nhanh,
    phone::text         AS metric,
    'TC'::text          AS type_data,
    nguon_moi_v2, nhom_nguon_moi_v2,
    campaign, actor_code, nhom_dv_muc_tieu_code,
    page_code_raw, NULL::text AS page_id_raw, account_id_raw, vk, ten_dv,
    local_k_raw, quoc_gia, nhom_dv_kh_quan_tam, nhom_dv_chinh_booking
FROM base
WHERE arrival_date::date >= '2025-08-01'::date
  AND total_received > 0
),  __dbt__cte__stg_frmacpr_google as (
-- =============================================================================
-- stg_frmacpr_google
-- PASS 5: Chi phí Google Ads cho Paris.
-- =============================================================================
WITH a AS (
    SELECT
        gap.date::date                                              AS ngay_chi_phi,
        gap.cost::text                                              AS chi_phi,
        gap.campaign                                                AS campaign_raw,
        SPLIT_PART(gap.campaign, '_', 2)                           AS nhom_dv_raw,
        SPLIT_PART(gap.campaign, '_', 1)                           AS chi_nhanh_raw,
        SPLIT_PART(gap.campaign, '_', 3)                           AS extra_info
    FROM "new_product"."public"."google_ad_paris" gap
    WHERE gap.date::date >= '2025-08-01'::date
)

SELECT
    'MD - GoogleAds'::text                                            AS nguon,
    'MD'::text                                                      AS nhom_nguon,
    'Google'::text                                                     AS channel,
    ngay_chi_phi                                                    AS ngay,
    CASE
        WHEN UPPER(nhom_dv_raw) LIKE '%KHAY TRONG%'
          OR (UPPER(nhom_dv_raw) LIKE '%NIỀNG RĂNG%' AND extra_info LIKE '%TRONG SUỐT%')
          OR UPPER(nhom_dv_raw) LIKE '%NIỀNG TRONG SUỐT%'         THEN 'Niềng răng khay trong'
        WHEN UPPER(nhom_dv_raw) LIKE '%NIỀNG RĂNG%'
          OR UPPER(nhom_dv_raw) LIKE '%NIENGRANG%'              THEN 'Niềng răng mắc cài'
        WHEN UPPER(nhom_dv_raw) = 'IMPLANT'
          OR UPPER(nhom_dv_raw) = '20/6'                           THEN 'Implant'
        WHEN UPPER(nhom_dv_raw) IN ('THƯƠNG HIỆU','THƯƠNG HIÊU','THUONGHIEU')                   THEN 'THUONG HIEU'
        WHEN UPPER(nhom_dv_raw) LIKE '%RĂNG SỨ%'                  THEN 'Răng sứ'
        WHEN UPPER(nhom_dv_raw) LIKE 'PHẪU THUẬT HÀM MẶT'        THEN 'PTHM'
        ELSE UPPER(nhom_dv_raw)
    END                                                             AS nhom_dv,
    CASE UPPER(chi_nhanh_raw)
        WHEN 'BD'   THEN 'BÌNH DƯƠNG'
        WHEN 'NA'   THEN 'NGHỆ AN'
        WHEN 'QN'   THEN 'QUẢNG NINH'
        WHEN 'BV'   THEN 'HỒ CHÍ MINH'
        WHEN 'HN'   THEN 'HÀ NỘI'
        WHEN 'HP'   THEN 'QUẢNG NINH'
        WHEN 'TH'   THEN 'THANH HÓA'
        WHEN 'TN'   THEN 'THÁI NGUYÊN'
        WHEN 'VINH' THEN 'VINH'
        WHEN 'ĐN'   THEN 'ĐÀ NẴNG'
        WHEN 'BMT'  THEN 'BUÔN MÊ THUỘT'
        WHEN 'BN'   THEN 'BẮC NINH'
        WHEN 'NTH'  THEN 'HỒ CHÍ MINH'
        WHEN 'CH'   THEN 'HỒ CHÍ MINH'
        WHEN 'BT'   THEN 'HÀ NỘI'
        WHEN 'TT'   THEN 'HÀ NỘI'
        ELSE chi_nhanh_raw
    END                                                             AS chi_nhanh,
    chi_phi                                                         AS metric,
    'google'::text                                                  AS type_data,
    -- Không có liên kết CRM, nhưng nhánh này là chi phí quảng cáo Google Ads
    -- -> mặc định cứng theo catalog utm_source thật của Paris (id=735
    -- 'Google_Ads', category 'Online').
    'Google_Ads'::text                                              AS nguon_moi_v2,
    'Online'::text                                                  AS nhom_nguon_moi_v2,
    -- campaign: raw gap.campaign. actor: luôn NULL — campaign Google Ads Paris
    -- đặt tên theo {chi_nhanh}_{nhom_dv}_{extra} (token 1 = mã chi nhánh),
    -- KHÔNG theo convention 9-token all_brand_mkt_camp của FB/TikTok, nên
    -- không tách actor được (giống Google bên func_report_marketing_ad_cost_kn).
    COALESCE(campaign_raw, 'KXĐ')::text                             AS campaign,
    NULL::text                                                      AS actor_code,
    -- nhom_dv_muc_tieu_code: luôn NULL, cùng lý do với actor_code — campaign
    -- Google Ads Paris không theo convention 9-token all_brand_mkt_camp.
    NULL::text                                                      AS nhom_dv_muc_tieu_code,
    -- vk/ten_dv/local_k_raw/quoc_gia/page_id_raw/account_id_raw: thêm
    -- 2026-09-11 — nhánh Google không có liên kết CRM lẫn khái niệm FB
    -- Page/Account -> luôn NULL.
    NULL::text                                                      AS vk,
    NULL::text                                                      AS ten_dv,
    NULL::text                                                      AS local_k_raw,
    NULL::text                                                      AS quoc_gia,
    NULL::text                                                      AS page_id_raw,
    NULL::text                                                      AS account_id_raw,
    NULL::text                                                      AS page_code_raw,
    NULL::text                                                      AS nhom_dv_kh_quan_tam,
    NULL::text                                                      AS nhom_dv_chinh_booking
FROM a
),  __dbt__cte__stg_frmacpr_tiktok as (
-- =============================================================================
-- stg_frmacpr_tiktok
-- PASS x: Chi phí TikTok Ads cho Paris.
-- Nguồn: tiktok_raw_ad (đồng bộ thủ công từ Google Sheet, không có cột brand ->
-- toàn bộ bảng được coi là dữ liệu Paris, xem LOGIC.md).
-- =============================================================================
WITH a AS (
    SELECT
        tra."date created"::date                                   AS ngay_chi_phi,
        tra."chi phí"::text                                        AS chi_phi,
        tra."tên chiến dịch"                                        AS campaign_raw,
        -- campaign_name dạng: prd_prtk002_{}_{}_<nhom_dv>_ib_mofub_trangnn_<variant>_<datecode>
        SPLIT_PART(tra."tên chiến dịch", '_', 5)                    AS nhom_dv_raw
    FROM "new_product"."public"."tiktok_raw_ad" tra
    WHERE tra."date created"::date >= '2025-08-01'::date
)

SELECT
    'MD - Tiktok'::text                                             AS nguon,
    'MD'::text                                                      AS nhom_nguon,
    'TikTok'::text                                                  AS channel,
    ngay_chi_phi                                                    AS ngay,
    CASE
        WHEN UPPER(nhom_dv_raw) LIKE '%NIENG%'                      THEN 'Niềng răng'
        WHEN UPPER(nhom_dv_raw) = 'IMPLANT'                         THEN 'Implant'
        WHEN UPPER(nhom_dv_raw) LIKE '%RANGSU%'
          OR UPPER(nhom_dv_raw) LIKE '%RANG SU%'                    THEN 'Răng sứ'
        ELSE UPPER(nhom_dv_raw)
    END                                                              AS nhom_dv,
    -- Vị trí chi nhánh trong campaign_name (phần "{}") chưa được điền ở dữ liệu
    -- hiện có -> tạm gán KXĐ, xem LOGIC.md để cập nhật khi có quy ước thật.
    'KXĐ'::text                                                     AS chi_nhanh,
    chi_phi                                                         AS metric,
    'tiktok'::text                                                  AS type_data,
    -- Không có liên kết CRM, nhưng nhánh này là chi phí quảng cáo TikTok
    -- -> mặc định cứng theo catalog utm_source thật của Paris (id=733
    -- 'Tiktok', category 'Online').
    'Tiktok'::text                                                  AS nguon_moi_v2,
    'Online'::text                                                  AS nhom_nguon_moi_v2,
    -- campaign/actor: toàn bộ campaign_name hiện có (verify 2026-09-10) đều
    -- token 1 = 'prd' -> nằm trong whitelist all_brand_mkt_camp, actor tách
    -- được ở token vị trí 8 (giống pattern "trangnn" ghi trong LOGIC.md).
    COALESCE(campaign_raw, 'KXĐ')::text                             AS campaign,
    CASE
        WHEN SPLIT_PART(campaign_raw, '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde')
            THEN SPLIT_PART(campaign_raw, '_', 8)
    END::text                                                       AS actor_code,
    -- nhom_dv_muc_tieu_code: token vị trí 5, cùng guard với actor_code.
    CASE
        WHEN SPLIT_PART(campaign_raw, '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde')
            THEN SPLIT_PART(campaign_raw, '_', 5)
    END::text                                                       AS nhom_dv_muc_tieu_code,
    -- vk/ten_dv/local_k_raw/quoc_gia/page_id_raw/account_id_raw: thêm
    -- 2026-09-11 — TikTok không có liên kết CRM lẫn khái niệm FB
    -- Page/Account -> luôn NULL.
    NULL::text                                                      AS vk,
    NULL::text                                                      AS ten_dv,
    NULL::text                                                      AS local_k_raw,
    NULL::text                                                      AS quoc_gia,
    NULL::text                                                      AS page_id_raw,
    NULL::text                                                      AS account_id_raw,
    NULL::text                                                      AS page_code_raw,
    NULL::text                                                      AS nhom_dv_kh_quan_tam,
    NULL::text                                                      AS nhom_dv_chinh_booking
FROM a
),  __dbt__cte__stg_frmacpr_inbox as (
-- =============================================================================
-- stg_frmacpr_inbox
-- PASS 14: Inbox Facebook Paris – số cuộc trò chuyện bắt đầu qua tin nhắn.
-- =============================================================================
WITH a AS (
    SELECT
        ipf.ngày                                                    AS date_raw,
        ipf."số cuộc trò chuyện bắt đầu qua tin nhắn"             AS ib,
        lpa.branch,
        ipf."tên quảng cáo"                                        AS campaign_raw,
        SPLIT_PART("tên quảng cáo", '_', 2)                       AS nhom_dv_raw,
        ipf."id page"                                              AS page_id_raw
    FROM "new_product"."public"."inbox_paris_fb" ipf
    LEFT JOIN "new_product"."public"."local_paris_adnet" lpa
           ON lpa.province = ipf.vùng
),

b AS (
    SELECT
        'FB'::text                                                  AS channel,
        date_raw::date                                              AS ngay,
        CASE nhom_dv_raw
            WHEN 'NRKT'      THEN 'Niềng răng khay trong'
            WHEN 'PTHM'      THEN 'PTHM'
            WHEN 'RANG SU'   THEN 'Răng sứ'
            WHEN 'IMPLANT'   THEN 'Implant'
            WHEN 'NIENG RANG' THEN 'Niềng răng mắc cài'
            ELSE nhom_dv_raw
        END                                                         AS nhom_dv,
        CASE UPPER(branch)
            WHEN 'HÀ NỘI'                        THEN 'HÀ NỘI'
            WHEN 'HỒ CHÍ MINH'                   THEN 'HỒ CHÍ MINH'
            WHEN 'NHA KHOA PARIS BẮC NINH'       THEN 'BẮC NINH'
            WHEN 'NHA KHOA PARIS HẢI PHÒNG'      THEN 'HẢI PHÒNG'
            WHEN 'NHA KHOA PARIS BUÔN MÊ THUỘT'  THEN 'BUÔN MÊ THUỘT'
            WHEN 'NHA KHOA PARIS ĐÀ NẴNG'        THEN 'ĐÀ NẴNG'
            WHEN 'NHA KHOA PARIS VINH'            THEN 'VINH'
            WHEN 'NHA KHOA PARIS THÁI NGUYÊN'    THEN 'THÁI NGUYÊN'
            WHEN 'NHA KHOA PARIS THANH HÓA'      THEN 'THANH HÓA'
            WHEN 'NHA KHOA PARIS BÌNH DƯƠNG'     THEN 'BÌNH DƯƠNG'
            WHEN 'NHA KHOA PARIS QUẢNG NINH'     THEN 'QUẢNG NINH'
            ELSE UPPER(branch)
        END                                                         AS chi_nhanh,
        ib,
        campaign_raw,
        page_id_raw
    FROM a
    WHERE ib IS NOT NULL
)

SELECT
    'MD - Facebook'::text       AS nguon,
    'MD'::text                  AS nhom_nguon,
    channel,
    ngay,
    nhom_dv,
    chi_nhanh,
    SUM(ib)::text               AS metric,
    'ib'::text                  AS type_data,
    -- Không có liên kết CRM, nhưng nhánh này là Inbox Facebook (nguon =
    -- 'MD - Facebook' ở trên) -> mặc định cứng theo catalog utm_source thật
    -- của Paris (id=731 'Facebook', category 'Online').
    'Facebook'::text            AS nguon_moi_v2,
    'Online'::text               AS nhom_nguon_moi_v2,
    COALESCE(campaign_raw, 'KXĐ')::text AS campaign,
    -- actor: campaign_name Inbox Paris đặt tên dạng {chi_nhanh}_{nhom_dv}_...
    -- (token 1 = mã chi nhánh: ALL/HCM/ĐN/HN/...), KHÔNG theo convention
    -- 9-token all_brand_mkt_camp -> guard dưới đây luôn ra NULL trên dữ liệu
    -- thật hiện tại (verify 2026-09-10). Vẫn viết dạng guard (không hard-code
    -- NULL) để tự động nhận actor nếu sau này đổi convention, giống page_code/
    -- nhom_dv ở model này.
    CASE
        WHEN SPLIT_PART(campaign_raw, '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde')
            THEN SPLIT_PART(campaign_raw, '_', 8)
    END::text                   AS actor_code,
    -- nhom_dv_muc_tieu_code: viết dạng guard như actor_code (không hard-code
    -- NULL) nhưng thực tế cũng luôn ra NULL trên dữ liệu thật hiện tại, vì
    -- cùng lý do actor_code NULL — token 1 của campaign Inbox Paris là mã chi
    -- nhánh, không thuộc convention 9-token all_brand_mkt_camp.
    CASE
        WHEN SPLIT_PART(campaign_raw, '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde')
            THEN SPLIT_PART(campaign_raw, '_', 5)
    END::text                   AS nhom_dv_muc_tieu_code,
    -- vk/ten_dv/local_k_raw/quoc_gia: không có liên kết CRM -> luôn NULL.
    NULL::text                  AS vk,
    NULL::text                  AS ten_dv,
    NULL::text                  AS local_k_raw,
    NULL::text                  AS quoc_gia,
    -- page_id_raw: thêm 2026-09-11 — inbox_paris_fb có sẵn cột "id page" (ID
    -- Trang Facebook thật của quảng cáo), tra tên qua dim_page ở mart — trực
    -- tiếp hơn cách func_report_marketing_ad_cost_kn làm cho Inbox (KN phải
    -- suy ra qua campaign_id -> dim_campaign -> dim_account vì
    -- m_inbox_kangnam không có sẵn page id).
    page_id_raw,
    -- account_id_raw: inbox_paris_fb không có cột account/ad_account ->
    -- luôn NULL (không suy ra được tài khoản FB như KN).
    NULL::text                  AS account_id_raw,
    NULL::text                  AS page_code_raw,
    NULL::text                  AS nhom_dv_kh_quan_tam,
    NULL::text                  AS nhom_dv_chinh_booking
FROM b
GROUP BY channel, ngay, nhom_dv, chi_nhanh, campaign_raw, page_id_raw
),  __dbt__cte__stg_frmacpr_doanh_so as (
-- =============================================================================
-- stg_frmacpr_doanh_so
-- PASS 6: Doanh số (DS) thanh toán cho Paris.
-- =============================================================================
-- Danh sách ad_account_id THẬT của Paris (lấy động từ cs_facebook_insight
-- brand_etl=3) — chặn rủi ro lẫn dữ liệu Kangnam khi join dim_camp_adset_ad/
-- dim_campaign (2 bảng build từ cs_facebook_insight KHÔNG lọc brand, xem
-- comment ở dưới).
WITH paris_fb_accounts AS (
    SELECT DISTINCT ad_account_id
    FROM "new_product"."public"."cs_facebook_insight"
    WHERE brand_etl = 3
)
SELECT
    CASE
       WHEN (ss2.org_source ilike '%display%' OR ss2.org_source ilike '%search%') AND ctsda.utm_source ilike '%Google_Search%' THEN 'MD - GoogleAds'
       ELSE ss2.org_source
    END                                                             AS nguon,
    ss2.org_category_code                                           AS nhom_nguon,
    CASE
        WHEN ss2.org_source LIKE '%Facebook%' THEN 'FB'
        WHEN ss2.org_source LIKE '%Seo%'      THEN 'Web'
        WHEN (ss2.org_source ilike '%display%' OR ss2.org_source ilike '%search%') 
              AND ctsda.utm_source ilike '%Google_Search%' THEN 'Google'
        WHEN ss2.org_source LIKE '%Hotline%'  THEN 'Web'
        WHEN ss2.org_source LIKE '%Tiktok%'  THEN 'TikTok'
        ELSE 'Khác'
    END                                                             AS kenh,
    spt.payment_date::date                                          AS ngay,
    TRIM(mndap.nhom_dv_cpo)                                         AS nhom_dv,
    CASE
        WHEN cl.overseas_vietnamese = 'marketing' THEN 'Việt Kiều'
        ELSE mrc.name
    END                                                             AS chi_nhanh,
    spt.payment::text                                               AS metric,
    'DS'::text                                                      AS type_data,
    COALESCE(us.name, monm.new_source_name)                         AS nguon_moi_v2,
    cat.name                                                        AS nhom_nguon_moi_v2,
    -- Chỉ nhận campaign_name khi account_id resolve được thực sự là 1 trong
    -- các tài khoản FB của Paris (pfa.ad_account_id IS NOT NULL) — xem gotcha
    -- "lẫn ad_id giữa brand" ở comment JOIN dim_camp_adset_ad bên dưới.
    COALESCE(CASE WHEN pfa.ad_account_id IS NOT NULL THEN dcam.campaign_name END, 'KXĐ')::text AS campaign,
    CASE
        WHEN pfa.ad_account_id IS NOT NULL
         AND SPLIT_PART(dcam.campaign_name, '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde')
            THEN SPLIT_PART(dcam.campaign_name, '_', 8)
    END::text                                                       AS actor_code,
    -- nhom_dv_muc_tieu_code: xem giải thích đầy đủ ở int_frmacpr_erp_conv.sql
    -- (cùng cơ chế nhom_dv_muc_tieu của func_report_marketing_ad_cost_kn).
    CASE
        WHEN pfa.ad_account_id IS NOT NULL
         AND SPLIT_PART(dcam.campaign_name, '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde')
            THEN SPLIT_PART(dcam.campaign_name, '_', 5)
    END::text                                                       AS nhom_dv_muc_tieu_code,
    -- page_code_raw/account_id_raw/vk/ten_dv/local_k_raw/quoc_gia/
    -- nhom_dv_kh_quan_tam/nhom_dv_chinh_booking: xem giải thích đầy đủ ở
    -- int_frmacpr_erp_conv.sql (cùng cơ chế).
    CASE
        WHEN pfa.ad_account_id IS NOT NULL
         AND SPLIT_PART(dcam.campaign_name, '_', 1) IN ('kgs','kbs','kwl','kwn','kdt','kal','prd','hh','vde')
            THEN SPLIT_PART(dcam.campaign_name, '_', 2)
    END::text                                                       AS page_code_raw,
    NULL::text                                                      AS page_id_raw,
    CASE WHEN pfa.ad_account_id IS NOT NULL THEN dcaa.account_id END::text AS account_id_raw,
    CASE WHEN cl.overseas_vietnamese = 'marketing' THEN 'VIỆT KIỀU' ELSE 'no' END AS vk,
    sp.product                                                      AS ten_dv,
    CASE
        WHEN rcs.name = 'Thành phố Hồ Chí Minh' THEN 'SÀI GÒN'
        WHEN rcs.name = 'Thành phố Hà Nội'       THEN 'Hà Nội'
        WHEN rcs.name IS NULL                      THEN 'KXĐ'
        WHEN rcs.code NOT LIKE '%VN-%'             THEN 'VIỆT KIỀU'
        ELSE rcs.name
    END                                                              AS local_k_raw,
    rc.name                                                          AS quoc_gia,
    dkq.first_product_group                                         AS nhom_dv_kh_quan_tam,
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
    END                                                              AS nhom_dv_chinh_booking
FROM "new_product"."public"."stag_payment_transfer"            spt
LEFT JOIN "new_product"."public"."crm_lead"                    cl
       ON cl.id = spt.crm_id AND cl.brand_etl = spt.brand_etl
LEFT JOIN "new_product"."public"."cs_ticket_api"                cta
       ON cta.ticket_id = cl.ticket_id AND cta.brand_id = cl.brand_etl
LEFT JOIN "new_product"."public"."cs_ticket_source_api"         ctsa
       ON cta.ticket_id = ctsa.ticket_id
LEFT JOIN "new_product"."public"."cs_ticket_source_detail_api"  ctsda
       ON ctsa.ticket_source_detail_id = ctsda.id
-- campaign/actor: dim_camp_adset_ad/dim_campaign (models/master_data) build từ
-- source('public','cs_facebook_insight') KHÔNG lọc brand -> đã bao gồm sẵn dữ
-- liệu Paris, dùng chung được với func_report_marketing_ad_cost_kn. Coverage
-- đo thực tế (2026-09-10, DS Paris từ 2025-08-01): chỉ ~3,4% (1.446/42.583)
-- payment khớp được ad_id -> campaign_name, do phần lớn cs_ticket_api.ad_id_value
-- NULL hoặc crm_lead không map được ticket. Xem LOGIC.md.
--
-- GOTCHA đã verify 2026-09-10: ad_id Facebook KHÔNG đảm bảo tách biệt theo
-- brand_etl trong cs_facebook_insight — cùng 1 ad_id (thậm chí cùng
-- ad_campaign_id) có thể xuất hiện đồng thời ở brand_etl=1 (Kangnam) VÀ
-- brand_etl=3 (Paris). dim_camp_adset_ad dedupe bằng ROW_NUMBER ORDER BY date
-- DESC (không phân biệt brand) nên có thể trả về account_id của Kangnam cho 1
-- ad_id Paris nếu bản ghi Kangnam mới hơn. Join thêm paris_fb_accounts để CHỈ
-- chấp nhận kết quả khi account_id resolve được thực sự thuộc Paris.
LEFT JOIN "new_product"."public"."dim_camp_adset_ad"                        dcaa
       ON dcaa.ad_id::text = SUBSTRING(cta.ad_id_value FROM '\d+')
LEFT JOIN paris_fb_accounts pfa ON pfa.ad_account_id = dcaa.account_id
-- dim_campaign dedupe RIÊNG theo ad_campaign_id (không theo account) nên nếu
-- campaign_id bị trùng chéo brand, dòng "thắng" ORDER BY date DESC có thể
-- thuộc brand khác dù dcaa/pfa đã xác nhận đúng account Paris. Thêm điều kiện
-- dcam.ad_account_id = dcaa.account_id để chỉ nhận campaign_name khi CÙNG
-- account đã verify, chặn tận gốc thay vì chỉ lọc qua pfa phía sau.
LEFT JOIN "new_product"."public"."dim_campaign"                             dcam
       ON dcam.campaign_id::text = dcaa.ad_campaign_id::text
      AND dcam.ad_account_id = dcaa.account_id
LEFT JOIN "new_product"."public"."view_stag_products"          sp
       ON sp.product_id = spt.product_id AND sp.brand_etl = spt.brand_etl
LEFT JOIN "new_product"."public"."stag_sources"                ss1
       ON ss1.old_id = cl.source_id
LEFT JOIN "new_product"."public"."stag_sources"                ss2
       ON ss2.old_id = ss1.id_pr
LEFT JOIN "new_product"."public"."m_nhom_dv_adnet_paris"       mndap
       ON mndap.default_code = sp.default_code AND sp.brand_etl = 3
LEFT JOIN "new_product"."public"."m_res_company"               mrc
       ON mrc.id = cl.company_id AND mrc.brand_etl = cl.brand_etl
LEFT JOIN "new_product"."public"."utm_source"                  us
       ON us.id = cl.new_source_id AND us.brand_id = cl.brand_etl
-- Fallback khi crm_lead.new_source_id NULL — xem int_frmacpr_erp_conv.sql
-- cho giải thích đầy đủ về gotcha fan-out và bảng mapping dùng chung.
LEFT JOIN LATERAL (
    SELECT new_source_name, new_source_category_id
    FROM "new_product"."public"."m_utm_source_old_new_map" m
    WHERE m.old_source_id = cl.source_id AND m.brand_etl = cl.brand_etl
      AND cl.new_source_id IS NULL
    ORDER BY m.new_source_id
    LIMIT 1
) monm ON TRUE
LEFT JOIN "new_product"."public"."crm_category_source"         cat
       ON cat.id = COALESCE(us.category_id, monm.new_source_category_id) AND cat.brand_etl = cl.brand_etl
LEFT JOIN "new_product"."public"."res_country_state"            rcs
       ON rcs.id = cl.state_id AND rcs.brand_etl = 3
LEFT JOIN "new_product"."public"."res_country"                  rc
       ON rc.id = cl.country_id AND rc.brand_etl = 3
LEFT JOIN __dbt__cte__stg_dv_khach_hang_quan_tam_paris         dkq
       ON dkq.crm_id = cl.id AND dkq.brand_etl = cl.brand_etl
LEFT JOIN __dbt__cte__stg_booking_nhom_dich_vu_chinh_paris     sbn
       ON sbn.crm_id = cl.id AND sbn.brand_etl = cl.brand_etl
WHERE spt.brand_etl = 3
  AND spt.payment_date >= '2025-08-01'::date
),  __dbt__cte__stg_frmacpr_targets as (
-- =============================================================================
-- stg_frmacpr_targets
-- PASS 7 & 8: Mục tiêu Lead và Chi phí từ bảng target daily Paris.
-- =============================================================================
SELECT
    'Mục tiêu'::text            AS nguon,
    'MD'::text                  AS nhom_nguon,
    'marketing'::text           AS kenh,
    date::date                  AS ngay,
    product_category            AS nhom_dv,
    'SCI'::text                 AS chi_nhanh,
    value::text                 AS metric,
    CASE
        WHEN type = 'Lead'      THEN 'target_lead'
        WHEN type = 'Chi phí'   THEN 'target_cost'
        ELSE type
    END                         AS type_data,
    null::text                  AS nguon_moi_v2,
    null::text                  AS nhom_nguon_moi_v2,
    -- Giữ NULL — "Mục tiêu" không phải traffic thật, không gắn với 1
    -- campaign/actor cụ thể nào (cùng lý do với nguon_moi_v2 ở trên).
    null::text                  AS campaign,
    null::text                  AS actor_code,
    null::text                  AS nhom_dv_muc_tieu_code,
    null::text                  AS vk,
    null::text                  AS ten_dv,
    null::text                  AS local_k_raw,
    null::text                  AS quoc_gia,
    null::text                  AS page_id_raw,
    null::text                  AS account_id_raw,
    null::text                  AS page_code_raw,
    null::text                  AS nhom_dv_kh_quan_tam,
    null::text                  AS nhom_dv_chinh_booking
FROM "new_product"."public"."view_ggs_paris_sm_target_daily"
WHERE type IN ('Lead', 'Chi phí')
),  __dbt__cte__int_frmacpr_union as (
-- =============================================================================
-- int_frmacpr_union
-- PASS FINAL (trước mart): Union tất cả nguồn dữ liệu Paris thành 1 luồng.
-- Thứ tự UNION giữ nguyên như trong stored function gốc.
-- nguon_moi_v2/nhom_nguon_moi_v2: "nguồn mới"/"nhóm nguồn mới" (utm_source/
-- crm_category_source qua crm_lead.new_source_id) — chỉ populate được cho
-- các nhánh có liên kết CRM (ERP conv: Lead/BK/BKHL/DC/TC, và Doanh số);
-- NULL cho các nhánh cost/target không có customer linkage (FB/Google/
-- TikTok/Inbox/Targets) — cùng cách xử lý như func_report_marketing_ad_cost_kn.
-- =============================================================================

-- ERP conversions (Lead, BK, BKHL, DC, TC)
SELECT nguon, nhom_nguon, kenh, ngay, nhom_dv, chi_nhanh, metric, type_data,
    nguon_moi_v2, nhom_nguon_moi_v2, campaign, actor_code, nhom_dv_muc_tieu_code,
    vk, ten_dv, local_k_raw, quoc_gia, page_id_raw, page_code_raw, account_id_raw,
    nhom_dv_kh_quan_tam, nhom_dv_chinh_booking
FROM __dbt__cte__int_frmacpr_erp_conv

UNION ALL

-- FB costs (Conversion + Brand)
SELECT nguon, nhom_nguon, channel AS kenh, ngay, nhom_dv, chi_nhanh, metric, type_data,
    nguon_moi_v2, nhom_nguon_moi_v2, campaign, actor_code, nhom_dv_muc_tieu_code,
    vk, ten_dv, local_k_raw, quoc_gia, page_id_raw, page_code_raw, account_id_raw,
    nhom_dv_kh_quan_tam, nhom_dv_chinh_booking
FROM "new_product"."public"."stg_fb_insight_full_pr"

UNION ALL

-- Google Ads cost
SELECT nguon, nhom_nguon, channel AS kenh, ngay, nhom_dv, chi_nhanh, metric, type_data,
    nguon_moi_v2, nhom_nguon_moi_v2, campaign, actor_code, nhom_dv_muc_tieu_code,
    vk, ten_dv, local_k_raw, quoc_gia, page_id_raw, page_code_raw, account_id_raw,
    nhom_dv_kh_quan_tam, nhom_dv_chinh_booking
FROM __dbt__cte__stg_frmacpr_google

UNION ALL

-- TikTok Ads cost
SELECT nguon, nhom_nguon, channel AS kenh, ngay, nhom_dv, chi_nhanh, metric, type_data,
    nguon_moi_v2, nhom_nguon_moi_v2, campaign, actor_code, nhom_dv_muc_tieu_code,
    vk, ten_dv, local_k_raw, quoc_gia, page_id_raw, page_code_raw, account_id_raw,
    nhom_dv_kh_quan_tam, nhom_dv_chinh_booking
FROM __dbt__cte__stg_frmacpr_tiktok

UNION ALL

-- Inbox Facebook
SELECT nguon, nhom_nguon, channel AS kenh, ngay, nhom_dv, chi_nhanh, metric, type_data,
    nguon_moi_v2, nhom_nguon_moi_v2, campaign, actor_code, nhom_dv_muc_tieu_code,
    vk, ten_dv, local_k_raw, quoc_gia, page_id_raw, page_code_raw, account_id_raw,
    nhom_dv_kh_quan_tam, nhom_dv_chinh_booking
FROM __dbt__cte__stg_frmacpr_inbox

UNION ALL

-- Doanh số
SELECT nguon, nhom_nguon, kenh, ngay, nhom_dv, chi_nhanh, metric, type_data,
    nguon_moi_v2, nhom_nguon_moi_v2, campaign, actor_code, nhom_dv_muc_tieu_code,
    vk, ten_dv, local_k_raw, quoc_gia, page_id_raw, page_code_raw, account_id_raw,
    nhom_dv_kh_quan_tam, nhom_dv_chinh_booking
FROM __dbt__cte__stg_frmacpr_doanh_so

UNION ALL

-- Targets (Lead + Cost)
SELECT nguon, nhom_nguon, kenh, ngay, nhom_dv, chi_nhanh, metric, type_data,
    nguon_moi_v2, nhom_nguon_moi_v2, campaign, actor_code, nhom_dv_muc_tieu_code,
    vk, ten_dv, local_k_raw, quoc_gia, page_id_raw, page_code_raw, account_id_raw,
    nhom_dv_kh_quan_tam, nhom_dv_chinh_booking
FROM __dbt__cte__stg_frmacpr_targets
), paris_pages AS (
    SELECT DISTINCT ON (facebook_page_id) facebook_page_id, page_name
    FROM "new_product"."public"."cs_facebook_insight"
    WHERE brand_etl = 3 AND facebook_page_id IS NOT NULL
    ORDER BY facebook_page_id, date DESC
),
paris_accounts_named AS (
    SELECT DISTINCT ON (ad_account_id) ad_account_id, ad_account_name
    FROM "new_product"."public"."cs_facebook_insight"
    WHERE brand_etl = 3 AND ad_account_id IS NOT NULL
    ORDER BY ad_account_id, date DESC
),
resolved AS (
    SELECT
        u.*,
        -- tinh_noi_raw: chuẩn hoá local_k_raw (bỏ tiền tố "Tỉnh"/"Thành phố",
        -- gộp case đặc biệt) — cùng regex đã dùng ở
        -- func_report_marketing_ad_cost_kn (int_frmack_region.sql).
        CASE WHEN u.local_k_raw ~~* '%thành phố%'
                 THEN regexp_replace(u.local_k_raw, '^Thành phố\s*', '')
             WHEN u.local_k_raw ~~* '%Tỉnh%'
                 THEN regexp_replace(u.local_k_raw, '^Tỉnh\s*', '')
             WHEN u.local_k_raw ~~ '%Bà Rịa%'
                 THEN 'Bà Rịa – Vũng Tàu'
             WHEN u.local_k_raw ~~* '%VIỆT KIỀU%'
                 THEN 'VIỆT KIỀU'
             ELSE u.local_k_raw
        END AS tinh_noi_raw
    FROM __dbt__cte__int_frmacpr_union u
)
SELECT
    r.nguon,
    r.nhom_nguon,
    r.kenh,
    r.ngay::timestamp AS "date",
    r.nhom_dv,
    r.chi_nhanh,
    r.metric  AS "dt",
    r.type_data,
    r.nguon_moi_v2,
    r.nhom_nguon_moi_v2,
    r.campaign,
    COALESCE(r.actor_code, 'KXĐ') AS actor,
    -- nhom_dv_muc_tieu: thêm 2026-09-11, cùng cơ chế đã dùng ở
    -- func_report_marketing_ad_cost_kn (README.md mục 10) — tra
    -- nhom_dv_muc_tieu_code (token vị trí 5 của campaign_name, đã tách sẵn ở
    -- tầng dưới) qua campaign_name_split (case-insensitive) để ra tên chuẩn.
    -- Độc lập với cột nhom_dv hiện có (nguồn khác, xem LOGIC.md). Luôn
    -- COALESCE(...,'KXĐ') — nhất quán với actor/campaign ở model này.
    COALESCE(cns_mt.nhom_dv, 'KXĐ') AS nhom_dv_muc_tieu,
    -- Cụm cột thêm 2026-09-11 — đối chiếu func_report_marketing_ad_cost_kn,
    -- xem LOGIC.md mục "Bổ sung cụm cột đối chiếu KN" để biết chi tiết nguồn/
    -- coverage/giới hạn từng cột. Luôn COALESCE(...,'KXĐ') — nhất quán với
    -- campaign/actor/nhom_dv_muc_tieu ở model này (khác KN, nơi một số cột để
    -- raw NULL ở vài stream).
    COALESCE(r.vk, 'KXĐ') AS vk,
    COALESCE(r.ten_dv, 'KXĐ') AS ten_dv,
    COALESCE(r.local_k_raw, 'KXĐ') AS local_k,
    COALESCE(r.tinh_noi_raw, 'KXĐ') AS tinh_noi,
    CASE WHEN r.tinh_noi_raw = 'Bà Rịa - Vũng Tàu'      THEN 'Hồ Chí Minh và lân cận'
         WHEN r.tinh_noi_raw ILIKE '%Lào Cai%'          THEN 'Miền Bắc mở rộng'
         WHEN r.tinh_noi_raw ILIKE '%Yên Bái%'          THEN 'Miền Bắc mở rộng'
         WHEN r.tinh_noi_raw ILIKE '%Huế%'              THEN 'Đà nẵng lân cận'
         WHEN r.tinh_noi_raw IS NULL OR grm.region IS NULL THEN 'KXĐ'
         ELSE grm.region
    END AS region,
    COALESCE(r.quoc_gia, 'KXĐ') AS quoc_gia,
    COALESCE(ccm.continent, 'KXĐ') AS chau_luc,
    COALESCE(dp.page_name, upc.page_name, 'KXĐ') AS page,
    COALESCE(r.page_id_raw, r.page_code_raw, 'KXĐ') AS page_id,
    COALESCE(da.ad_account_name, 'KXĐ') AS account_fb,
    COALESCE(r.nhom_dv_kh_quan_tam, 'KXĐ') AS nhom_dv_kh_quan_tam,
    COALESCE(r.nhom_dv_chinh_booking, 'KXĐ') AS nhom_dv_chinh_booking
FROM resolved r
LEFT JOIN LATERAL (
    SELECT nhom_dv FROM "new_product"."public"."campaign_name_split"
    WHERE UPPER(campain_name_split) = UPPER(r.nhom_dv_muc_tieu_code) LIMIT 1
) cns_mt ON TRUE
-- region: ggs_region_map (bảng dùng chung với KN, location->miền) — các case
-- đặc biệt "Hồ Chí Minh và lân cận"/"Miền Bắc mở rộng"/"Đà nẵng lân cận" vốn
-- hiệu chỉnh theo mạng lưới chi nhánh KN, giữ nguyên để tái dùng logic có
-- sẵn, cần rà soát lại nếu miền/phân vùng kinh doanh của Paris khác KN.
LEFT JOIN "new_product"."public"."ggs_region_map" grm
       ON grm.location = r.tinh_noi_raw
-- chau_luc: ucbt_country_continent (dùng chung với KN, không brand-scoped).
LEFT JOIN "new_product"."public"."ucbt_country_continent" ccm
       ON ccm.country = r.quoc_gia
-- page: 2 nguồn tra song song, không xung đột vì khác namespace giá trị —
-- page_id_raw (Cost_fb_cd/th/ib) và page_code_raw (Lead/BK/BKHL/DC/TC/DS,
-- token vị trí 2 của campaign_name, tra qua ucbt_page_config — đã verify
-- 2026-09-11 page_code Paris luôn có tiền tố riêng "pr..." (prfb/prtk/przl/
-- prig), KHÔNG trùng brand khác, an toàn không cần lọc thêm).
--
-- GOTCHA phát hiện 2026-09-11 (vá ngay khi thêm): KHÔNG dùng dim_page/
-- dim_account (models/master_data) cho page_id_raw/account_id_raw — 2 bảng
-- này build từ cs_facebook_insight KHÔNG lọc brand và dedupe THUẦN theo
-- page_id/account_id (ROW_NUMBER ORDER BY date DESC, không phân biệt brand),
-- CÙNG LỚP RỦI RO đã vá cho dim_campaign ở int_frmacpr_erp_conv.sql. Verify
-- thực tế: facebook_page_id VÀ ad_account_id đều CÓ trùng chéo giữa
-- brand_etl=1 (Kangnam) và brand_etl=3 (Paris) trong cs_facebook_insight (vd.
-- ad_account_id='act_1741025749489548' — chính account PR dùng để phân biệt
-- Cost_fb_th — cũng xuất hiện ở brand_etl=1). Tra qua dim_page/dim_account
-- hiện tại "may mắn" vẫn ra đúng tên Paris (đã kiểm 3 page_id ví dụ), nhưng
-- không an toàn về lâu dài (Kangnam có dữ liệu mới hơn có thể làm page/
-- account_fb của Paris âm thầm đổi thành tên Kangnam) — giống hệt lý do đã
-- vá dim_campaign. Fix: bỏ qua dim_page/dim_account, JOIN thẳng vào
-- paris_pages/paris_accounts_named (CTE dedupe ở đầu file, CHỈ trong phạm vi
-- Paris) thay vì bảng dùng chung không lọc brand.
LEFT JOIN paris_pages dp ON dp.facebook_page_id = r.page_id_raw
LEFT JOIN LATERAL (
    SELECT page_name FROM "new_product"."public"."ucbt_page_config"
    WHERE page_code = r.page_code_raw LIMIT 1
) upc ON TRUE
-- account_fb: cùng fix gotcha như page ở trên — JOIN paris_accounts_named
-- thay vì dim_account (dùng chung, không lọc brand). account_id_raw ở nhóm
-- CRM đã qua verify pfa/paris_fb_accounts ở tầng dưới (chắc chắn là 1 trong
-- các account Paris), nên lọc brand_etl=3 ở đây chỉ là lớp bảo vệ thứ 2,
-- không đổi kết quả; ở nhóm Cost_fb_cd/th đây là lớp bảo vệ DUY NHẤT (trước
-- đây không có).
LEFT JOIN paris_accounts_named da ON da.ad_account_id = r.account_id_raw