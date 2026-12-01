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

WITH  __dbt__cte__stg_frmack_cs_tickets as (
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
), base AS (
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