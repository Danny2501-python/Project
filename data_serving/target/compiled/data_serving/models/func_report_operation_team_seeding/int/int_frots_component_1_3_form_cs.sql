-- Pass 1.3: Nhân viên seeding từ Caresoft (form không có trong Odoo Seeding)
WITH  __dbt__cte__stg_frots_caresoft_tickets as (
-- Pass 1.2: Caresoft Tickets (dịch thẳng từ v1 cte_caresoft)


SELECT DISTINCT ON (cta.ticket_id)
    cta.ticket_id,
    TRIM(BOTH FROM SPLIT_PART(ccf.value_lable, ']', 2)) AS nhanvien_seeding,
    cta.brand_id,
    cta.created_at,
    CASE WHEN cta.requester = 'NaN' THEN NULL ELSE (cta.requester::jsonb ->> 'phone_no')  END AS phone,
    CASE WHEN cta.requester = 'NaN' THEN NULL ELSE (cta.requester::jsonb ->> 'username') END AS customer,
    cta.updated_at
FROM "new_product"."public"."cs_ticket_api" cta
CROSS JOIN LATERAL jsonb_array_elements(cta.custom_fields::jsonb) AS cf(item)
LEFT JOIN "new_product"."public"."cs_custom_fields" ccf
    ON ccf.value_id = (cf.item ->> 'value')
WHERE cta.created_at >= '2025-08-01'::TIMESTAMP
  AND (
        ((cf.item ->> 'id')::INT = 9791 AND cta.brand_id = 1) OR
        ((cf.item ->> 'id')::INT = 5868 AND cta.brand_id = 3) OR
        ((cf.item ->> 'id')::INT = 5982 AND cta.brand_id = 4)
  )
ORDER BY cta.ticket_id, cta.updated_at DESC
),  __dbt__cte__stg_frots_seeding_form as (
-- Pass 1.1: Seeding Form từ Odoo (dịch thẳng từ v1 cte_seeding_form)


SELECT
    a.*,
    ifps.page_name,
    ifps.doctor,
    ifps.page_link
FROM "new_product"."public"."seeding_form" a
LEFT JOIN "new_product"."public"."import_fb_page_seeding" ifps
    ON a.interactive_proof = ifps.page_link
WHERE a.response ILIKE '%Seeding%'
  AND a.create_day::DATE >= '2025-08-01'
  AND a.user_id <> 25
), b AS (
    SELECT
        ticket_id,
        MAX(nhanvien_seeding) AS nhanvien_seeding,
        MAX(created_at)       AS create_date,
        MAX(brand_id)         AS brand_id,
        MAX(phone)            AS phone,
        MAX(customer)         AS customer
    FROM __dbt__cte__stg_frots_caresoft_tickets
    WHERE nhanvien_seeding IS NOT NULL
      AND nhanvien_seeding NOT IN ('', 'Mặc định')
      AND nhanvien_seeding NOT ILIKE '%test%'
      AND customer NOT ILIKE '%test%'
    GROUP BY ticket_id
)
SELECT
    'form-' || ticket_id            AS ids,
    phone::TEXT                     AS phone,
    'FORM-' || ticket_id            AS tên,
    b.create_date                   AS ngày,
    NULL::TEXT                      AS phieu_thanh_toan,
    'Form'                          AS bảng,
    ticket_id::TEXT                 AS ticket_id,
    b.customer                      AS ten_kh,
    b.nhanvien_seeding              AS "nhân viên",
    CASE
        WHEN b.brand_id = 1 THEN 'Kangnam'
        WHEN b.brand_id = 3 THEN 'Paris'
        WHEN b.brand_id = 4 THEN 'Hồng Hà'
        ELSE b.brand_id::TEXT
    END                             AS "thương hiệu",
    NULL::TEXT                      AS "chi nhánh",
    b.brand_id                      AS thuonghieuphanquyen,
    NULL::TEXT                      AS "dịch vụ",
    NULL::TEXT                      AS "nhóm dịch vụ",
    NULL::NUMERIC                   AS prepayment_amount,
    NULL::TEXT                      AS payment_type,
    'Seeding (Form)'                AS source,
    NULL::TEXT                      AS page_name,
    NULL::TEXT                      AS page_link,
    NULL::TEXT                      AS doctor,
    NULL::INT                       AS brand_etl,
    NULL::TEXT                      AS create_by,
    NULL::TEXT                      AS create_by_department
FROM b
WHERE NOT EXISTS (
    SELECT 1 FROM __dbt__cte__stg_frots_seeding_form sf
    WHERE sf.ticket_id::TEXT = b.ticket_id::TEXT
)