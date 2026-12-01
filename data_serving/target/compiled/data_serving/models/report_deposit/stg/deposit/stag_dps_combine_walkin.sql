with __dbt__cte__dps_smarw as (
select 
       name,
        (date + '7:00:00'::interval) date,
        (service_date_start + '7:00:00'::interval) service_date_start  ,
        state,
        brand_etl,
        booking_id,
        id, 
        sale_order_id
from "new_product"."public"."sh_medical_appointment_register_walkin"
),  __dbt__cte__dps_crm_lead as (
SELECT 
        id,
        arrival_date, 
        contact_name, 
        code_customer, 
        name, 
        phone, 
        type_crm_id ,
        create_by, 
        source_id, 
        brand_etl,
        partner_id
    FROM "new_product"."public"."crm_lead" 
    WHERE type_crm_id <>3
),  __dbt__cte__dps_cline as (
select 
	id, 
	crm_id,
	brand_etl, 
	consultants_1, 
	product_id, 
	total,
	total_received,
	create_date, 
	stage, 
	number_used 
from  "new_product"."public"."crm_line" 
---where number_used = 0
) --Merge để lấy thông tin liên quan bảng phiếu khám
select 
        smarw."name" as pk, 
        smarw.date as ngay_kham,
        case when smarw.service_date_start is null then smarw.date
        else smarw.service_date_start
        end as ngay_lam_dv, 
        smarw.booking_id,
        smarw.state as trang_thai,
        cl."name" as bk, 
        smarw.id as walkin_id,
        sp.product as sp,
        sp.product_id ,
        sol.crm_line_id,
        cl2.number_used,
        sp.product_category ,
        cl2.stage , 
        cl2.total as tien_phai_thu,
        cl2.total_received as tien_da_thu,
        cl.code_customer as ma_kh,
        cl2.consultants_1,
        cl.partner_id,
        cl2.brand_etl brand_etl_cl2,
        smarw.brand_etl  brand_etl_smarw,
        cl2.id clineid
from __dbt__cte__dps_smarw smarw
left join __dbt__cte__dps_crm_lead cl on smarw.booking_id = cl.id and smarw.brand_etl=cl.brand_etl
left join "new_product"."public"."sh_walkin_service_rel" swsr  on swsr.walkin_id = smarw.id and smarw.brand_etl = swsr.brand_etl
left join  "new_product"."public"."sh_medical_health_center_service" smhcs on smhcs.id = swsr.service_id and smhcs.brand_etl = swsr.brand_etl
left join  "new_product"."public"."sale_order_line" sol on sol.order_id = smarw.sale_order_id and sol.brand_etl = smarw.brand_etl
left join __dbt__cte__dps_cline cl2 on cl2.id = sol.crm_line_id and cl2.brand_etl = sol.brand_etl 
left join "new_product"."public"."view_stag_products"  sp on sp.product_id = cl2.product_id and sp.brand_etl = cl2.brand_etl
where smarw.state ='Completed'