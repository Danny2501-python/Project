

with __dbt__cte__stg_frots_caresoft_tickets as (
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
),  __dbt__cte__int_frots_component_1_3_form_cs as (
-- Pass 1.3: Nhân viên seeding từ Caresoft (form không có trong Odoo Seeding)
WITH b AS (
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
),  __dbt__cte__int_frots_component_2_form_odoo as (
-- Pass 2: Form từ Odoo Seeding
SELECT
    rb.brand_etl || '-form-' || sf.id                               AS ids,
    TRIM(REPLACE(sf.phone, ' ', ''))                                AS phone,
    sf.code_form                                                     AS tên,
    sf.create_date + INTERVAL '7 hours'                             AS ngày,
    NULL::TEXT                                                       AS phieu_thanh_toan,
    'Form'                                                           AS bảng,
    sf.ticket_id::TEXT                                               AS ticket_id,
    sf.name                                                          AS ten_kh,
    su.name                                                          AS "nhân viên",
    rb.name                                                          AS "thương hiệu",
    mrc.name                                                         AS "chi nhánh",
    rb.id                                                            AS thuonghieuphanquyen,
    TRIM(UPPER(REGEXP_REPLACE(sf.service, '\s+', ' ', 'g')))        AS "dịch vụ",
    NULL::TEXT                                                       AS "nhóm dịch vụ",
    NULL::INT                                                        AS prepayment_amount,
    NULL::TEXT                                                       AS payment_type,
    'Seeding (Form)'                                                 AS source,
    sf.page_name,
    sf.page_link,
    sf.doctor,
    NULL::INT                                                        AS brand_etl,
    NULL::TEXT                                                       AS create_by,
    NULL::TEXT                                                       AS create_by_department
FROM __dbt__cte__stg_frots_seeding_form sf
LEFT JOIN "new_product"."public"."seeding_user" su         ON su.id = sf.user_id
LEFT JOIN "new_product"."public"."seeding_res_company" src ON sf.company_id = src.id
LEFT JOIN "new_product"."public"."m_res_company" mrc       ON mrc.company_code = src.code AND mrc.brand_etl = 7
LEFT JOIN "new_product"."public"."res_brand" rb            ON rb.id = mrc.brand_id AND rb.brand_etl = 7
WHERE rb.id NOT IN (2, 5, 4)
),  __dbt__cte__int_frots_component_3_lead as (
-- Pass 3: Lead (dịch thẳng từ v1 cte_lead)


SELECT
    cl.brand_etl || '-lead-' || cl.id                   AS ids,
    cl.phone,
    cl.name                                              AS tên,
    cl.create_date + INTERVAL '7 hours'                 AS ngày,
    NULL::TEXT                                           AS phieu_thanh_toan,
    'Lead'                                               AS bảng,
    cl.ticket_id::TEXT                                   AS ticket_id,
    cl.contact_name                                      AS ten_kh,
    cc.nhanvien_seeding                                  AS "nhân viên",
    rb.name                                              AS "thương hiệu",
    res_c.name                                           AS "chi nhánh",
    rb.id                                                AS thuonghieuphanquyen,
    sp.product                                           AS "dịch vụ",
    sp.product_category                                  AS "nhóm dịch vụ",
    NULL::INT                                            AS prepayment_amount,
    NULL::TEXT                                           AS payment_type,
    CASE WHEN cl.brand_id = 3 THEN ss1.org_source ELSE ss.source END AS source,
    sf.page_name,
    sf.page_link,
    sf.doctor,
    cl.brand_etl::INT,
    employee.employee                                    AS create_by,
    employee.department                                  AS create_by_department
FROM "new_product"."public"."crm_lead" cl
LEFT JOIN "new_product"."public"."crm_line" cl2
    ON cl2.crm_id = cl.id AND cl2.brand_etl = cl.brand_etl
LEFT JOIN "new_product"."public"."view_stag_products" sp
    ON cl2.product_id = sp.product_id AND cl2.brand_etl = sp.brand_etl
LEFT JOIN "new_product"."public"."m_res_company" res_c
    ON res_c.id = cl.company_id AND res_c.brand_etl = cl.brand_etl
LEFT JOIN "new_product"."public"."res_brand" rb
    ON rb.id = res_c.brand_id AND rb.brand_etl = res_c.brand_etl
LEFT JOIN __dbt__cte__stg_frots_caresoft_tickets cc
    ON cc.ticket_id::TEXT = cl.ticket_id::TEXT
LEFT JOIN __dbt__cte__stg_frots_seeding_form sf
    ON sf.ticket_id::TEXT = cl.ticket_id::TEXT
LEFT JOIN "new_product"."public"."stag_sources" ss
    ON ss.old_id = cl.source_id
LEFT JOIN "new_product"."public"."stag_sources" ss1
    ON ss1.old_id = ss.id_pr
LEFT JOIN "new_product"."public"."view_stag_employees_user" employee
    ON employee.user_id = cl.create_uid AND employee.brand_etl = cl.brand_etl
WHERE cl.active IS TRUE
  AND cl.type = 'lead'
  AND cl.create_date >= '2025-08-01'::TIMESTAMP
  AND cl.stage_id IN (8, 18, 7)
  AND (CASE WHEN cl.brand_id = 3 THEN ss1.org_source ELSE ss.source END)
      ILIKE ANY (ARRAY['%MD - Phát triển cộng đồng%', '%seeding%', 'MD - Affiliate'])
),  __dbt__cte__int_frots_component_4_booking as (
-- Pass 4: Booking (dịch thẳng từ v1 cte_booking)


SELECT
    cl.brand_etl || '-book-' || cl.id                   AS ids,
    cl.phone,
    cl.name                                              AS tên,
    cl.create_date + INTERVAL '7 hours'                 AS ngày,
    NULL::TEXT                                           AS phieu_thanh_toan,
    'Booking'                                            AS bảng,
    cl.ticket_id::TEXT                                   AS ticket_id,
    cl.contact_name                                      AS ten_kh,
    cc.nhanvien_seeding                                  AS "nhân viên",
    rb.name                                              AS "thương hiệu",
    res_c.name                                           AS "chi nhánh",
    rb.id                                                AS thuonghieuphanquyen,
    sp.product                                           AS "dịch vụ",
    sp.product_category                                  AS "nhóm dịch vụ",
    NULL::INT                                            AS prepayment_amount,
    NULL::TEXT                                           AS payment_type,
    CASE WHEN cl.brand_id = 3 THEN ss1.org_source ELSE ss.source END AS source,
    sf.page_name,
    sf.page_link,
    sf.doctor,
    cl.brand_etl::INT,
    employee.employee                                    AS create_by,
    employee.department                                  AS create_by_department
FROM "new_product"."public"."crm_lead" cl
LEFT JOIN "new_product"."public"."crm_line" cl2
    ON cl2.crm_id = cl.id AND cl2.brand_etl = cl.brand_etl
LEFT JOIN "new_product"."public"."view_stag_products" sp
    ON cl2.product_id = sp.product_id AND cl2.brand_etl = sp.brand_etl
LEFT JOIN "new_product"."public"."m_res_company" res_c
    ON res_c.id = cl.company_id AND res_c.brand_etl = cl.brand_etl
LEFT JOIN "new_product"."public"."res_brand" rb
    ON rb.id = res_c.brand_id AND rb.brand_etl = res_c.brand_etl
LEFT JOIN __dbt__cte__stg_frots_caresoft_tickets cc
    ON cc.ticket_id::TEXT = cl.ticket_id::TEXT
LEFT JOIN __dbt__cte__stg_frots_seeding_form sf
    ON sf.ticket_id::TEXT = cl.ticket_id::TEXT
LEFT JOIN "new_product"."public"."stag_sources" ss
    ON ss.old_id = cl.source_id
LEFT JOIN "new_product"."public"."stag_sources" ss1
    ON ss1.old_id = ss.id_pr
LEFT JOIN "new_product"."public"."view_stag_employees_user" employee
    ON employee.user_id = cl.create_uid AND employee.brand_etl = cl.brand_etl
WHERE cl.active IS TRUE
  AND cl.type = 'opportunity'
  AND cl.create_date >= '2025-08-01'::TIMESTAMP
  AND (CASE WHEN cl.brand_id = 3 THEN ss1.org_source ELSE ss.source END)
      ILIKE ANY (ARRAY['%MD - Phát triển cộng đồng%', '%seeding%', 'MD - Affiliate'])
),  __dbt__cte__int_frots_component_5_booking_date as (
-- Pass 5: Booking Date (dịch thẳng từ v1 cte_booking_date)
-- Lưu ý: v1 KHÔNG filter booking_date IS NOT NULL, dòng booking_date NULL vẫn xuất hiện


SELECT
    cl.brand_etl || '-bookd-' || cl.id                  AS ids,
    cl.phone,
    cl.name                                              AS tên,
    cl.booking_date + INTERVAL '7 hours'                AS ngày,
    NULL::TEXT                                           AS phieu_thanh_toan,
    'Booking date'                                       AS bảng,
    cl.ticket_id::TEXT                                   AS ticket_id,
    cl.contact_name                                      AS ten_kh,
    cc.nhanvien_seeding                                  AS "nhân viên",
    rb.name                                              AS "thương hiệu",
    res_c.name                                           AS "chi nhánh",
    rb.id                                                AS thuonghieuphanquyen,
    sp.product                                           AS "dịch vụ",
    sp.product_category                                  AS "nhóm dịch vụ",
    NULL::INT                                            AS prepayment_amount,
    NULL::TEXT                                           AS payment_type,
    CASE WHEN cl.brand_id = 3 THEN ss1.org_source ELSE ss.source END AS source,
    sf.page_name,
    sf.page_link,
    sf.doctor,
    cl.brand_etl::INT,
    employee.employee                                    AS create_by,
    employee.department                                  AS create_by_department
FROM "new_product"."public"."crm_lead" cl
LEFT JOIN "new_product"."public"."crm_line" cl2
    ON cl2.crm_id = cl.id AND cl2.brand_etl = cl.brand_etl
LEFT JOIN "new_product"."public"."view_stag_products" sp
    ON cl2.product_id = sp.product_id AND cl2.brand_etl = sp.brand_etl
LEFT JOIN "new_product"."public"."m_res_company" res_c
    ON res_c.id = cl.company_id AND res_c.brand_etl = cl.brand_etl
LEFT JOIN "new_product"."public"."res_brand" rb
    ON rb.id = res_c.brand_id AND rb.brand_etl = res_c.brand_etl
LEFT JOIN __dbt__cte__stg_frots_caresoft_tickets cc
    ON cc.ticket_id::TEXT = cl.ticket_id::TEXT
LEFT JOIN __dbt__cte__stg_frots_seeding_form sf
    ON sf.ticket_id::TEXT = cl.ticket_id::TEXT
LEFT JOIN "new_product"."public"."stag_sources" ss
    ON ss.old_id = cl.source_id
LEFT JOIN "new_product"."public"."stag_sources" ss1
    ON ss1.old_id = ss.id_pr
LEFT JOIN "new_product"."public"."view_stag_employees_user" employee
    ON employee.user_id = cl.create_uid AND employee.brand_etl = cl.brand_etl
WHERE cl.active IS TRUE
  AND cl.type = 'opportunity'
  AND cl.create_date >= '2025-08-01'::TIMESTAMP
  AND (CASE WHEN cl.brand_id = 3 THEN ss1.org_source ELSE ss.source END)
      ILIKE ANY (ARRAY['%MD - Phát triển cộng đồng%', '%seeding%', 'MD - Affiliate'])
),  __dbt__cte__int_frots_component_6_arrival as (
-- Pass 6: Đến cửa (dịch thẳng từ v1 cte_arrival)


SELECT
    cl.brand_etl || '-đc-' || cl.id                     AS ids,
    cl.phone,
    cl.name                                              AS tên,
    cl.arrival_date + INTERVAL '7 hours'                AS ngày,
    NULL::TEXT                                           AS phieu_thanh_toan,
    'Đến cửa'                                            AS bảng,
    cl.ticket_id::TEXT                                   AS ticket_id,
    cl.contact_name                                      AS ten_kh,
    cc.nhanvien_seeding                                  AS "nhân viên",
    rb.name                                              AS "thương hiệu",
    res_c.name                                           AS "chi nhánh",
    rb.id                                                AS thuonghieuphanquyen,
    sp.product                                           AS "dịch vụ",
    sp.product_category                                  AS "nhóm dịch vụ",
    NULL::INT                                            AS prepayment_amount,
    NULL::TEXT                                           AS payment_type,
    CASE WHEN cl.brand_id = 3 THEN ss1.org_source ELSE ss.source END AS source,
    sf.page_name,
    sf.page_link,
    sf.doctor,
    cl.brand_etl::INT,
    employee.employee                                    AS create_by,
    employee.department                                  AS create_by_department
FROM "new_product"."public"."crm_lead" cl
LEFT JOIN "new_product"."public"."crm_line" cl2
    ON cl2.crm_id = cl.id AND cl2.brand_etl = cl.brand_etl
LEFT JOIN "new_product"."public"."view_stag_products" sp
    ON cl2.product_id = sp.product_id AND cl2.brand_etl = sp.brand_etl
LEFT JOIN "new_product"."public"."m_res_company" res_c
    ON res_c.id = cl.company_id AND res_c.brand_etl = cl.brand_etl
LEFT JOIN "new_product"."public"."res_brand" rb
    ON rb.id = res_c.brand_id AND rb.brand_etl = res_c.brand_etl
LEFT JOIN __dbt__cte__stg_frots_caresoft_tickets cc
    ON cc.ticket_id::TEXT = cl.ticket_id::TEXT
LEFT JOIN __dbt__cte__stg_frots_seeding_form sf
    ON sf.ticket_id::TEXT = cl.ticket_id::TEXT
LEFT JOIN "new_product"."public"."stag_sources" ss
    ON ss.old_id = cl.source_id
LEFT JOIN "new_product"."public"."stag_sources" ss1
    ON ss1.old_id = ss.id_pr
LEFT JOIN "new_product"."public"."view_stag_employees_user" employee
    ON employee.user_id = cl.create_uid AND employee.brand_etl = cl.brand_etl
WHERE cl.active IS TRUE
  AND cl.type = 'opportunity'
  AND cl.arrival_date >= '2025-08-01'::TIMESTAMP
  AND (CASE WHEN cl.brand_id = 3 THEN ss1.org_source ELSE ss.source END)
      ILIKE ANY (ARRAY['%MD - Phát triển cộng đồng%', '%seeding%', 'MD - Affiliate'])
),  __dbt__cte__int_frots_component_7_success as (
-- Pass 7: Thành công (dịch thẳng từ v1 cte_success)


SELECT
    cl.brand_etl || '-tc-' || cl.id                     AS ids,
    cl.phone,
    cl.name                                              AS tên,
    cl.arrival_date + INTERVAL '7 hours'                AS ngày,
    ap.name                                              AS phieu_thanh_toan,
    'Thành công'                                         AS bảng,
    cl.ticket_id::TEXT                                   AS ticket_id,
    cl.contact_name                                      AS ten_kh,
    cc.nhanvien_seeding                                  AS "nhân viên",
    rb.name                                              AS "thương hiệu",
    res_c.name                                           AS "chi nhánh",
    rb.id                                                AS thuonghieuphanquyen,
    sp.product                                           AS "dịch vụ",
    sp.product_category                                  AS "nhóm dịch vụ",
    capd.prepayment_amount,
    ap.payment_type,
    CASE WHEN cl.brand_id = 3 THEN ss1.org_source ELSE ss.source END AS source,
    sf.page_name,
    sf.page_link,
    sf.doctor,
    cl.brand_etl::INT,
    employee.employee                                    AS create_by,
    employee.department                                  AS create_by_department
FROM "new_product"."public"."crm_lead" cl
JOIN "new_product"."public"."crm_line" cl2
    ON cl2.crm_id = cl.id AND cl2.brand_etl = cl.brand_etl
JOIN "new_product"."public"."crm_account_payment_detail" capd
    ON cl2.id = capd.crm_line_id AND cl2.brand_etl = capd.brand_etl
JOIN "new_product"."public"."account_payment" ap
    ON ap.id = capd.account_payment_id AND ap.brand_etl = capd.brand_etl
LEFT JOIN __dbt__cte__stg_frots_caresoft_tickets cc
    ON cc.ticket_id::TEXT = cl.ticket_id::TEXT
LEFT JOIN __dbt__cte__stg_frots_seeding_form sf
    ON sf.ticket_id::TEXT = cl.ticket_id::TEXT
LEFT JOIN "new_product"."public"."view_stag_employees_user" employee
    ON employee.user_id = cl.create_uid AND employee.brand_etl = cl.brand_etl
LEFT JOIN "new_product"."public"."view_stag_products" sp
    ON cl2.product_id = sp.product_id AND cl2.brand_etl = sp.brand_etl
LEFT JOIN "new_product"."public"."m_res_company" res_c
    ON res_c.id = cl.company_id AND res_c.brand_etl = cl.brand_etl
LEFT JOIN "new_product"."public"."res_brand" rb
    ON rb.id = res_c.brand_id AND rb.brand_etl = res_c.brand_etl
LEFT JOIN "new_product"."public"."stag_sources" ss
    ON ss.old_id = cl.source_id
LEFT JOIN "new_product"."public"."stag_sources" ss1
    ON ss1.old_id = ss.id_pr
WHERE cl.active IS TRUE
  AND cl.type = 'opportunity'
  AND cl.arrival_date >= '2025-08-01'::TIMESTAMP
  AND ap.state = 'posted'
  AND capd.prepayment_amount > 0
  AND (CASE WHEN cl.brand_id = 3 THEN ss1.org_source ELSE ss.source END)
      ILIKE ANY (ARRAY['%MD - Phát triển cộng đồng%', '%seeding%', 'MD - Affiliate'])
),  __dbt__cte__int_frots_component_8_sales_erp as (
-- Pass 8: Doanh số ERP (dịch thẳng từ v1 cte_sales_erp)
-- Company/Brand: từ vctpsp.company_id (không phải cl.company_id)
-- Product: từ vctpsp.product_id (không phải cl2.product_id)


SELECT
    CONCAT(vctpsp.brand_etl, '-', vctpsp.id)            AS ids,
    cl.phone,
    cl.name                                              AS tên,
    vctpsp.payment_date                                  AS ngày,
    vctpsp.ma_phieu                                      AS phieu_thanh_toan,
    'Doanh số'                                           AS bảng,
    cl.ticket_id::TEXT                                   AS ticket_id,
    cl.contact_name                                      AS ten_kh,
    cc.nhanvien_seeding                                  AS "nhân viên",
    rb.name                                              AS "thương hiệu",
    mrc.name                                             AS "chi nhánh",
    rb.id                                                AS thuonghieuphanquyen,
    sp.product                                           AS "dịch vụ",
    sp.product_category                                  AS "nhóm dịch vụ",
    vctpsp.payment                                       AS prepayment_amount,
    vctpsp.payment_type,
    CASE WHEN cl.brand_id = 3 THEN ss1.org_source ELSE ss.source END AS source,
    sf.page_name,
    sf.page_link,
    sf.doctor,
    cl.brand_etl::INT,
    employee.employee                                    AS create_by,
    employee.department                                  AS create_by_department
FROM "new_product"."public"."stag_payment_transfer" vctpsp
LEFT JOIN "new_product"."public"."crm_lead" cl
    ON cl.id = vctpsp.crm_id AND cl.brand_etl = vctpsp.brand_etl
LEFT JOIN "new_product"."public"."m_res_company" mrc
    ON mrc.id = vctpsp.company_id AND mrc.brand_etl = vctpsp.brand_etl
LEFT JOIN "new_product"."public"."res_brand" rb
    ON rb.id = mrc.brand_id AND rb.brand_etl = mrc.brand_etl
LEFT JOIN "new_product"."public"."view_stag_products" sp
    ON vctpsp.product_id = sp.product_id AND vctpsp.brand_etl = sp.brand_etl
LEFT JOIN __dbt__cte__stg_frots_caresoft_tickets cc
    ON cc.ticket_id::TEXT = cl.ticket_id::TEXT
LEFT JOIN __dbt__cte__stg_frots_seeding_form sf
    ON sf.ticket_id::TEXT = cl.ticket_id::TEXT
LEFT JOIN "new_product"."public"."view_stag_employees_user" employee
    ON employee.user_id = cl.create_uid AND employee.brand_etl = cl.brand_etl
LEFT JOIN "new_product"."public"."stag_sources" ss
    ON ss.old_id = cl.source_id
LEFT JOIN "new_product"."public"."stag_sources" ss1
    ON ss1.old_id = ss.id_pr
WHERE vctpsp.payment_date::DATE >= '2025-08-01'
  AND (CASE WHEN cl.brand_id = 3 THEN ss1.org_source ELSE ss.source END)
      ILIKE ANY (ARRAY['%MD - Phát triển cộng đồng%', '%seeding%', 'MD - Affiliate'])
) SELECT * FROM __dbt__cte__int_frots_component_1_3_form_cs
UNION ALL
SELECT * FROM __dbt__cte__int_frots_component_2_form_odoo
UNION ALL
SELECT * FROM __dbt__cte__int_frots_component_3_lead
UNION ALL
SELECT * FROM __dbt__cte__int_frots_component_4_booking
UNION ALL
SELECT * FROM __dbt__cte__int_frots_component_5_booking_date
UNION ALL
SELECT * FROM __dbt__cte__int_frots_component_6_arrival
UNION ALL
SELECT * FROM __dbt__cte__int_frots_component_7_success
UNION ALL
SELECT * FROM __dbt__cte__int_frots_component_8_sales_erp