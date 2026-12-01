with __dbt__cte__stg_rpcas_crm_line_info as (
-- Bảng stg_rpcas_crm_line_info: bảng thông tin booking line
SELECT 
    vseu2.employee                                  as ng_tao,
    cl2.stage                                       as tt_line_ps,
    cl2.id                                          as id_line_ps,
    sp2.product                                     as dv,
    smhcs.product_id                                as ma_dv,
    vseu.employee                                   as tu_van1,
    vseu.department                                 as pb_tu_van1,
    cl.create_by_department                        as pb_ng_tao,
    ss."source"                                     as nguon_book_ps,
    cl.code_customer                                as ma_kh, 
    cl.id                                           as id_crm_lead_ps, 
    vseu2.department_id                             as ma_pb_tu_van1, 
    cl."name"                                       as booking_ps , 
    date(cl2.create_date + '07:00:00'::interval)    as ngay_tao, 
    cs."name"                                       as tt_book , 
    spt.ma_phieu                                    as ma_phieu, 
    spt.payment_date                                as payment_date, 
    spt.payment                                     as doanh_so, 
    spt.company_id                                  as company_id , 
    spt.id                                          as id
FROM
    "new_product"."public"."crm_lead" cl
    left join "new_product"."public"."crm_stage" cs on cl.stage_id = cs.id and cl.brand_etl = cs.brand_etl
    left join "new_product"."public"."stag_sources" ss on cl.source_id = ss.old_id and cl.brand_etl = ss.brand_etl
    left join "new_product"."public"."crm_line" cl2 on cl.id = cl2.crm_id and cl.brand_etl = cl2.brand_etl
    left join "new_product"."public"."view_stag_employees_user" vseu on cl.create_by = vseu.user_id and cl.brand_etl = vseu.brand_etl
    left join "new_product"."public"."view_stag_employees_user" vseu2 on cl2.consultants_1 = vseu2.user_id and cl2.brand_etl = vseu2.brand_etl
    left join "new_product"."public"."sh_medical_health_center_service" smhcs on smhcs.id = cl2.service_id and smhcs.brand_etl = cl2.brand_etl
    left join "new_product"."public"."view_stag_products" sp2 on sp2.product_id = smhcs.product_id and sp2.brand_etl = smhcs.brand_etl
    left join "new_product"."public"."stag_payment_transfer" spt on spt.crm_id = cl.id and spt.clineid = cl2.id and spt.brand_etl = cl.brand_etl and spt.brand_etl = cl2.brand_etl
WHERE cl2.stage <> 'cancel' and cl.type_crm_id = 2
),  __dbt__cte__stg_rpcas_crm_line_product_info as (
-- Bảng stg_rpcas_crm_line_info: bảng thông tin booking line
select 
    vseu."employee"                                     as ng_tao, 
    clp.stage_line_product                              as tt_line_ps, 
    clp.id                                              as id_line_ps, 
    sp2.product                                         as dv, 
    clp.product_id                                      as ma_dv, 
    vseu2."employee"                                    as tu_van1, 
    vseu2."department"                                  as pb_tu_van1, 
    cl.create_by_department                             as pb_ng_tao, 
    us."source"                                         as nguon_book_ps, 
    cl.code_customer                                    as ma_kh, 
    cl.id                                               as id_crm_lead_ps, 
    vseu2.department_id                                 as ma_pb_tu_van1, 
    cl."name"                                           as booking_ps , 
    date(clp.create_date + '07:00:00'::interval)        as ngay_tao, 
    cs."name"                                           as tt_book , 
    spt.ma_phieu                                        as ma_phieu, 
    spt.payment_date                                    as payment_date, 
    spt.payment                                         as doanh_so, 
    spt.company_id                                      as company_id , 
    spt.id                                              as id
from "new_product"."public"."crm_lead" cl 
    left join "new_product"."public"."crm_stage" cs on cs.id = cl.stage_id and cs.brand_etl = cl.brand_etl
    left join "new_product"."public"."stag_sources" us on us.old_id = cl.source_id and us.brand_etl = cl.brand_etl
    left join "new_product"."public"."crm_line_product" clp on clp.booking_id = cl.id and clp.brand_etl = cl.brand_etl
    left join "new_product"."public"."view_stag_employees_user" vseu on cl.create_by = vseu.user_id and vseu.brand_etl = cl.brand_etl
    left join "new_product"."public"."view_stag_employees_user" vseu2 on vseu2.user_id = clp.consultants_1 and vseu2.brand_etl = clp.brand_etl
    left join "new_product"."public"."view_stag_products" sp2 on sp2.product_id = clp.product_id and sp2.brand_etl = clp.brand_etl
    left join "new_product"."public"."stag_payment_transfer" spt 
        on spt.crm_id = cl.id 
        and spt.clineid = clp.id 
        and spt.brand_etl = cl.brand_etl 
        and spt.brand_etl = clp.brand_etl
where clp.stage_line_product <> 'cancel' and cl.type_crm_id = 2
) -- Bảng int_rpcas_ps: union bảng stg_rpcas_crm_line_info và stg_rpcas_crm_line_product_info 
SELECT * FROM __dbt__cte__stg_rpcas_crm_line_info 

UNION ALL 

SELECT * FROM __dbt__cte__stg_rpcas_crm_line_product_info