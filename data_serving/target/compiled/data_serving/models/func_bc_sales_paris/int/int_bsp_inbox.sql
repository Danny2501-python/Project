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
) -- =============================================================================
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