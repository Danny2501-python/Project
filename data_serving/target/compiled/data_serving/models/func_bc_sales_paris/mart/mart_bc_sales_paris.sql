
with __dbt__cte__stg_bsp_cs_service_category as (
-- =============================================================================
-- stg_bsp_cs_service_category  (Pass 2.1)
-- Lấy nhóm dịch vụ từ custom_fields của cs_contact_api (extracted_id = 6920).
-- Giá trị dạng CSV được unnest thành từng dòng riêng.
-- =============================================================================
WITH json_data AS (
    SELECT
        id,
        (jsonb_array_elements(custom_fields::jsonb) ->> 'id')::int    AS extracted_id,
        (jsonb_array_elements(custom_fields::jsonb) ->> 'value')       AS extracted_value
    FROM "new_product"."public"."cs_contact_api"
    WHERE brand_id = 3
),
filtered AS (
    SELECT
        id,
        TRIM(',' FROM REPLACE(extracted_value, ' ', ''))               AS extracted_value
    FROM json_data
    WHERE extracted_id = 6920
)
SELECT
    id,
    UNNEST(string_to_array(COALESCE(extracted_value::text, '0,0'), ',')) AS extracted_value_not_null
FROM filtered
),  __dbt__cte__stg_bsp_cs_company as (
-- =============================================================================
-- stg_bsp_cs_company  (Pass 2.2)
-- Lấy chi nhánh từ custom_fields của cs_ticket_api (extracted_id = 5981).
-- Group by ticket_id để lấy custom_fields mới nhất, rồi unnest JSON array.
-- =============================================================================
WITH temp_1 AS (
    SELECT
        ticket_id,
        MAX(custom_fields) AS custom_fields
    FROM "new_product"."public"."cs_ticket_api"
    WHERE brand_id = 3
    GROUP BY ticket_id
),
temp_2 AS (
    SELECT
        ticket_id,
        (jsonb_array_elements(custom_fields::jsonb) ->> 'id')::int    AS extracted_id,
        jsonb_array_elements(custom_fields::jsonb) ->> 'value'         AS extracted_value
    FROM temp_1
)
SELECT
    ticket_id,
    TRIM(',' FROM REPLACE(extracted_value, ' ', ''))                   AS extracted_value
FROM temp_2
WHERE extracted_value <> '-1'
  AND extracted_id = 5981
),  __dbt__cte__int_bsp_inbox as (
-- =============================================================================
-- int_bsp_inbox  (Pass 3)
-- Inbox Facebook: lấy rank=1 (cuộc hội thoại đầu tiên mỗi khách),
-- map nhóm dịch vụ qua cs_custom_fields_kh, chi nhánh qua cs_company + m_res_company.
-- phong_ban: nếu là sales thuộc table_team_sale_paris → tên team, ngược lại lấy từ CRM.
-- =============================================================================
SELECT
    a.ad_id,
    'Inbox'::text                                                      AS bang,
    TEXT(a.ticket)                                                     AS ticket_id,
    TEXT(a.khach_id)                                                   AS requester_id,
    UPPER(tts.name)                                                    AS nv,
    tts.work_email,
    a.ngay_tao_khach                                                   AS date,
    a.nguon,
    chi_nhanh.name                                                     AS chi_nhanh,
    ccfk.value_lable                                                   AS nhom_dv,
    a.username                                                         AS ten_khach,
    NULL::text                                                         AS ma_booking,
    CASE WHEN tts.work_email IS NOT NULL
         THEN 'Sales & Marketing Thương hiệu Paris'
         ELSE vseu.department
    END                                                                AS phong_ban,
    1 thu_tu,
    0 line_id,
    0 tong_tien,
    0 crm_id
FROM "new_product"."public"."stg_bsp_ranked_contacts" a
LEFT JOIN __dbt__cte__stg_bsp_cs_service_category x
       ON x.id = a.khach_id
LEFT JOIN "new_product"."public"."cs_custom_fields_kh" ccfk
       ON ccfk.value_id = x.extracted_value_not_null
LEFT JOIN __dbt__cte__stg_bsp_cs_company cc
       ON TEXT(cc.ticket_id) = TEXT(a.ticket)
LEFT JOIN "new_product"."public"."cs_custom_fields" ccf2
       ON cc.extracted_value = ccf2.value_id
LEFT JOIN "new_product"."public"."m_res_company" chi_nhanh
       ON chi_nhanh.brand_etl = 3
      AND chi_nhanh.company_code = REPLACE(
              LEFT(ccf2.value_lable, POSITION(']' IN ccf2.value_lable) - 1),
              '[', '')
LEFT JOIN "new_product"."public"."table_team_sale_paris" tts
       ON tts.work_email = a.mail_nv
LEFT JOIN "new_product"."public"."view_stag_employees_user" vseu
       ON vseu.work_email = a.mail_nv AND vseu.brand_etl = 3
LEFT JOIN "new_product"."public"."m_facebook_page_kangnam" mfpk
       ON mfpk.id = a.page_fb
WHERE a.rank = 1
),  __dbt__cte__int_bsp_crm_union as (
-- =============================================================================
-- int_bsp_crm_union  (Pass 5–10)
-- UNION ALL 6 stream CRM từ stg_bsp_crm_base.
-- Cột 4 (requester_id) giữ: sdt cho Lead/BK/HL/DC/TC, text(doanh_so) cho DS.
-- DS dùng phong_ban_nguoi_tao1 thay vì phong_ban_nguoi_tao.
-- =============================================================================

-- Lead_total (Pass 5): loai_ban_ghi=1, trang_thai hợp lệ, nhom_dv không phải Sản Phẩm

WITH base AS MATERIALIZED (
    SELECT *
    FROM "new_product"."public"."stg_bsp_crm_base"
    WHERE nhom_dv IS NOT NULL
      AND nhom_dv NOT IN ('SAN PHAM', 'Sản Phẩm')
)
SELECT
    'ad'::text                        AS ad_id,
    'Lead_total'::text                AS bang,
    ticket_id,
    sdt                               AS requester_id,
    nv,
    work_email,
    DATE(ngay_tao)                    AS date,
    nguon,
    chinhanh                          AS chi_nhanh,
    nhom_dv,
    ten_khach,
    ma_booking,
    phong_ban_nguoi_tao               AS phong_ban,
    thu_tu,
    line_id,
    tong_tien,
    crm_id
FROM base
WHERE loai_ban_ghi = 1
  AND trang_thai IN ('Tiềm năng', 'Tham khảo', 'Đặt lịch')
  -- AND nhom_dv <> 'Sản Phẩm'
  -- AND nhom_dv IS NOT NULL

UNION ALL

-- BK - Booking (Pass 6): loai_ban_ghi=2
SELECT
    'ad'::text,
    'BK'::text,
    ticket_id,
    sdt,
    nv,
    work_email,
    DATE(ngay_tao),
    nguon,
    chinhanh,
    nhom_dv,
    ten_khach,
    ma_booking,
    phong_ban_nguoi_tao,
    thu_tu,
    line_id,
    tong_tien,
    crm_id
FROM base
WHERE loai_ban_ghi = 2
  -- AND nhom_dv <> 'SAN PHAM'
  -- AND nhom_dv IS NOT NULL

UNION ALL

-- HL - Hẹn lịch (Pass 7): date = ngay_hl
SELECT
    'ad'::text,
    'HL'::text,
    ticket_id,
    sdt,
    nv,
    work_email,
    DATE(ngay_hl),
    nguon,
    chinhanh,
    nhom_dv,
    ten_khach,
    ma_booking,
    phong_ban_nguoi_tao,
    thu_tu,
    line_id,
    tong_tien,
    crm_id
FROM base
WHERE loai_ban_ghi = 2
  -- AND nhom_dv <> 'SAN PHAM'
  -- AND nhom_dv IS NOT NULL

UNION ALL

-- DC - Đến cửa (Pass 8): date = ngay_dc
SELECT
    'ad'::text,
    'DC'::text,
    ticket_id,
    sdt,
    nv,
    work_email,
    DATE(ngay_dc),
    nguon,
    chinhanh,
    nhom_dv,
    ten_khach,
    ma_booking,
    phong_ban_nguoi_tao,
    thu_tu,
    line_id,
    tong_tien,
    crm_id
FROM base
WHERE loai_ban_ghi = 2
  -- AND nhom_dv <> 'SAN PHAM'
  -- AND nhom_dv IS NOT NULL

UNION ALL

-- TC - Thành công (Pass 9): doanh_so > 0, date = ngay_den_cua
SELECT
    'ad'::text,
    'TC'::text,
    ticket_id,
    sdt,
    nv,
    work_email,
    DATE(ngay_den_cua),
    nguon,
    chinhanh,
    nhom_dv,
    ten_khach,
    ma_booking,
    phong_ban_nguoi_tao,
    thu_tu,
    line_id,
    tong_tien,
    crm_id
FROM base
WHERE loai_ban_ghi = 2
  AND doanh_so > 0
  -- AND nhom_dv <> 'SAN PHAM'
  -- AND nhom_dv IS NOT NULL

UNION ALL

-- DS - Doanh số (Pass 10): metric = doanh_so, date = ngay_tt, phong_ban từ _tao1
SELECT
    'ad'::text,
    'DS'::text,
    ticket_id,
    TEXT(doanh_so)                    AS requester_id,
    nv,
    work_email,
    DATE(ngay_tt),
    nguon,
    chinhanh,
    nhom_dv,
    ten_khach,
    ma_booking,
    phong_ban_nguoi_tao1              AS phong_ban,
    thu_tu,
    line_id,
    tong_tien,
    crm_id
FROM base
WHERE loai_ban_ghi = 2
  -- AND nhom_dv <> 'SAN PHAM'
  -- AND nhom_dv IS NOT NULL
),  __dbt__cte__int_bsp_fb_cost as (
-- =============================================================================
-- int_bsp_fb_cost  (Pass 11)
-- Chi phí Facebook Ads cho Paris (account id IN 7,8,9).
-- Quy đổi USD → VND: spend * 23500.
-- chi_nhanh map từ viết tắt (segment 1 của tên ad set) → tên đầy đủ.
-- nhom_dv lấy từ segment 2 của tên ad set.
-- =============================================================================
WITH base AS (
    SELECT
        cfaai."date"                                                   AS ngay_chi_phi,
        CASE WHEN cfaai.fb_account_currency = 'USD'
             THEN cfaai.spend * 23500
             ELSE cfaai.spend
        END                                                            AS metric,
        cfaai.fb_ad_ad_id                                              AS ad_id,
        cfac2.name                                                     AS camp_name,
        cfaa2.name                                                     AS acc_name,
        split_part(cfas.name, '_', 2)                                  AS nhom_dv,
        split_part(cfas.name, '_', 1)                                  AS chi_nhanh_raw,
        1 thu_tu,
        0 line_id,
        0 tong_tien
    FROM "new_product"."public"."core_facebook_ad_ad_insight" cfaai
    LEFT JOIN "new_product"."public"."core_facebook_ad_ad" cfaa
           ON cfaa.fb_ad_ad_id = cfaai.fb_ad_ad_id
    LEFT JOIN "new_product"."public"."core_facebook_ad_set" cfas
           ON cfas.fb_ad_set_id = cfaa.fb_ad_set_id
    LEFT JOIN "new_product"."public"."core_facebook_ad_campaign" cfac2
           ON cfac2.fb_ad_campaign_id = cfas.fb_ad_campaign_id
    LEFT JOIN "new_product"."public"."core_facebook_ad_account" cfaa2
           ON cfaa2.ad_account_id = cfac2.fb_ad_account_id
    WHERE cfaa2.id IN (7, 8, 9)
      AND cfaai."date" > '2022-01-01'
)
SELECT
    'ad'::text                                                         AS ad_id,
    'Chi_phi'::text                                                    AS bang,
    'text'::text                                                       AS ticket_id,
    TEXT(metric)                                                       AS requester_id,
    'nhanvien'::text                                                   AS nv,
    'email'::text                                                      AS work_email,
    DATE(ngay_chi_phi)                                                 AS date,
    'Facebook'::text                                                   AS nguon,
    CASE UPPER(chi_nhanh_raw)
        WHEN 'HN'        THEN 'HÀ NỘI'
        WHEN 'HCM'       THEN 'HỒ CHÍ MINH'
        WHEN 'VK'        THEN 'Việt Kiều'
        WHEN 'VIET KIEU' THEN 'Việt Kiều'
        WHEN 'BN'        THEN 'NHA KHOA PARIS BẮC NINH'
        WHEN 'HP'        THEN 'NHA KHOA PARIS HẢI PHÒNG'
        WHEN 'BMT'       THEN 'NHA KHOA PARIS BUÔN MÊ THUỘT'
        WHEN 'ĐN'        THEN 'NHA KHOA PARIS ĐÀ NẴNG'
        WHEN 'CH'        THEN 'HỒ CHÍ MINH'
        WHEN 'VINH'      THEN 'NHA KHOA PARIS VINH'
        WHEN 'TN'        THEN 'NHA KHOA PARIS THÁI NGUYÊN'
        WHEN 'TH'        THEN 'NHA KHOA PARIS THANH HÓA'
        WHEN 'BD'        THEN 'NHA KHOA PARIS BÌNH DƯƠNG'
        WHEN 'QN'        THEN 'NHA KHOA PARIS QUẢNG NINH'
        WHEN 'BV'        THEN 'HỒ CHÍ MINH'
        WHEN 'NTH'       THEN 'HỒ CHÍ MINH'
        ELSE UPPER(chi_nhanh_raw)
    END                                                                AS chi_nhanh,
    nhom_dv,
    'ten_khach'::text                                                  AS ten_khach,
    'ma_booking'::text                                                 AS ma_booking,
    'phong_ban'::text                                                  AS phong_ban,
    thu_tu,
    line_id,
    tong_tien,
    0 crm_id
FROM base
) -- =============================================================================
-- mart_bc_sales_paris  (Pass 12 — Final output)
-- UNION ALL theo thứ tự gốc:
--   Stream 1 (Inbox)    : int_bsp_inbox
--   Stream 2 (CRM)      : int_bsp_crm_union (Lead/BK/HL/DC/TC/DS)
--   Stream 3 (Chi phí)  : int_bsp_fb_cost
-- =============================================================================

SELECT * FROM __dbt__cte__int_bsp_inbox

UNION ALL

SELECT * FROM __dbt__cte__int_bsp_crm_union

UNION ALL

SELECT * FROM __dbt__cte__int_bsp_fb_cost