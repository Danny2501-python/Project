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
) -- Pass 7: Thành công (dịch thẳng từ v1 cte_success)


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