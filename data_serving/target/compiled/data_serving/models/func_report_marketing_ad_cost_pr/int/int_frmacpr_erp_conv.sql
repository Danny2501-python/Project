-- =============================================================================
-- int_frmacpr_erp_conv
-- PASS 9–13: Lead, BK, BKHL, DC, TC từ dữ liệu CRM Paris.
-- Sử dụng lại stg_frmacpr_leads_lines làm base, join thêm metadata.
-- =============================================================================
-- Danh sách ad_account_id THẬT của Paris (lấy động từ cs_facebook_insight
-- brand_etl=3, không hard-code) — dùng để chặn rủi ro lẫn dữ liệu Kangnam khi
-- join dim_camp_adset_ad/dim_campaign (2 bảng build từ cs_facebook_insight
-- KHÔNG lọc brand, xem comment ở CTE base bên dưới).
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
), paris_fb_accounts AS (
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