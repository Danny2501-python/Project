with __dbt__cte__stg_frots_seeding_form as (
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
) -- Pass 2: Form từ Odoo Seeding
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